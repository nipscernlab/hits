#!/usr/bin/env python3
"""HITS regression: builds and runs every golden configuration and compares
each one bit-for-bit against its frozen baseline.

    python verification/regress.py                  # every build
    python verification/regress.py sim paper        # a subset
    python verification/regress.py --create <build> # CREATE a missing golden

Three groups of builds, so a failure says WHAT broke:
  core            HITS ALONE, up to the ADC quantization (hits_tb.v, only rtl/ is
                  compiled). If one fails, the CORE changed.
  bus             the configuration bus (hits_config_tb.v):
                  hits loaded through the bus against a hits_core built with the same
                  configuration, compared word by word and cycle by cycle.
  reconstruction  the PZC of the board with the ARM ALONE (pzc_tb.v, only
                  pzc_ped_track.v is compiled), on a synthetic input made by the
                  testbench. If it fails, the PZC changed; the simulator is not in it.

Exit 0 only if EVERY requested build is bit-identical to its golden AND no
step reports an error. A correct golden does not absolve a broken run: any
iverilog/vvp error -- including "$readmem: Unable to open" -- fails the build
even when the waveform matches (lesson of 2026-09-14, when the golden of the
FENICS + estimator build turned out to freeze a run whose recip.mem was never read).

A vvp that DIES (non-zero exit, nothing on its output) is re-run up to twice
and listed at the end: on a machine short of memory the process gets killed
mid-simulation, with no error of its own (same finding as TODO item 15 of the
yanc repo). A complete but wrong waveform still fails at once.

--create writes the golden of a build that has none yet, from a clean run, and
refuses to overwrite an existing one: changing a golden is a decision made in
review, by hand, in the same commit as the change that justifies it.

Requires iverilog/vvp on PATH. Runs from any cwd.
"""
import glob
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERIF = os.path.join(ROOT, "verification")
GOLDENS = os.path.join(VERIF, "goldens")
TESTBENCHES = os.path.join(VERIF, "testbenches")

# the testbenches, all in verification/testbenches/: folder (the simulation cwd),
# testbench, top, VCD it writes ($dumpfile is hardcoded in each tb) and what gets compiled
PROJECTS = {
    "core": (TESTBENCHES,
                  "hits_tb.v", "hits_tb", "hits_tb.vcd",
                  ("rtl/*.v", "rtl/hits/*.v", "rtl/components/*/*.v")),
    # the configuration bus: a self-checking testbench that loads through the bus of hits
    # what a hits_core next to it gets as constants, and compares both
    "bus": (TESTBENCHES,
            "hits_config_tb.v", "hits_config_tb", "hits_config_tb.vcd",
            ("rtl/*.v", "rtl/hits/*.v", "rtl/components/*/*.v")),
    # the PZC of the board with the ARM, alone, on a synthetic input (2026-12-11, issue #50)
    "reconstruction": (TESTBENCHES,
            "pzc_tb.v", "pzc_tb", "pzc_tb.vcd",
            ("projects/de10_nano_arm/hardware/reconstruction/pzc/pzc_ped_track.v",)),
}

# name: (project, macros, golden)
# The default simulator is xoshiro + FENICS shaper + segmented energy + Gaussian noise, sigma = 4 (no macro).
BUILDS = {
    # HITS alone, default generator (RNG_TYPE = "xoshiro")
    "sim":           ("core", [], "hits_tb_golden.vcd"),
    "sim_legacy":    ("core", ["USE_SHAPER_LEGACY"],
                      "hits_tb_golden_legacy.vcd"),
    "sim_csa_cr4rc": ("core", ["USE_SHAPER_CSA_CR4RC"],
                      "hits_tb_golden_csa_cr4rc.vcd"),
    # the three inverse-CDF noise tables with xoshiro (the default until 2026-10-02)
    "sim_noise_tables": ("core", ["USE_NOISE_TABLES"],
                      "hits_tb_golden_noise_tables.vcd"),
    # the three inverse-CDF energy tables with xoshiro (the default until 2026-10-08)
    "sim_energy_tables": ("core", ["USE_ENERGY_TABLES"],
                      "hits_tb_golden_energy_tables.vcd"),
    # the SBCCI 2025 generator (RNG_TYPE = "round_robin", default until 2026-09-28)
    "sim_round_robin": ("core", ["USE_RNG_ROUND_ROBIN"],
                      "hits_tb_golden_round_robin.vcd"),
    "sim_round_robin_legacy": ("core", ["USE_RNG_ROUND_ROBIN", "USE_SHAPER_LEGACY"],
                      "hits_tb_golden_round_robin_legacy.vcd"),
    # THE HITS OF FABIO'S SENSORS JOURNAL PAPER (tag paper-jsen-2026): round-robin
    # generator + CSA/CR-4RC shaper without its input register + the sigma = 8
# noise tables + the truncating ADC. Its golden is
    # FROZEN (see FROZEN).
    "paper":         ("core", ["USE_RNG_ROUND_ROBIN", "USE_SHAPER_CSA_CR4RC",
                                    "USE_NOISE_SIGMA8", "USE_ADC_FLOOR",
                                    "USE_SHAPER_NO_PIPE", "USE_OCC_PAPER"],
                      "hits_tb_golden_paper.vcd"),
    # THE HITS OF THE REVISED PAPER (revision R1 of the Sensors Journal paper):
    # the current default with the CSA/CR-4RC shaper and the Lorenzetti energy
    # spectrum (energy_seg_lorenzetti.mif, occupancy 65530/65536). Its golden is
    # FROZEN (see FROZEN).
    "paper_r1":      ("core", ["USE_SHAPER_CSA_CR4RC", "USE_ENERGY_LORENZETTI"],
                      "hits_tb_golden_paper_r1.vcd"),
    # the leap-forward generator (RNG_TYPE = "leap")
    "sim_leap":      ("core", ["USE_RNG_LEAP"], "hits_tb_golden_leap.vcd"),
    "sim_leap_legacy": ("core", ["USE_RNG_LEAP", "USE_SHAPER_LEGACY"],
                      "hits_tb_golden_leap_legacy.vcd"),
    "sim_leap_csa_cr4rc": ("core", ["USE_RNG_LEAP", "USE_SHAPER_CSA_CR4RC"],
                      "hits_tb_golden_leap_csa_cr4rc.vcd"),
    # the phase of the pulse (2026-10-17), with the two shapers that have one: a fixed
    # phase of +8 steps (+3.125 ns) and a jitter per hit of sigma = 1 ns
    "sim_phase":     ("core", ["USE_PHASE0=8"], "hits_tb_golden_phase.vcd"),
    "sim_jitter":    ("core", ["USE_PHASE_SIGMA_PS=1000"], "hits_tb_golden_jitter.vcd"),
    "sim_phase_csa_cr4rc": ("core", ["USE_SHAPER_CSA_CR4RC", "USE_PHASE0=8"],
                      "hits_tb_golden_phase_csa_cr4rc.vcd"),
    "sim_jitter_csa_cr4rc": ("core", ["USE_SHAPER_CSA_CR4RC", "USE_PHASE_SIGMA_PS=1000"],
                      "hits_tb_golden_jitter_csa_cr4rc.vcd"),
    # the CR-RC^n shaper (2026-11-29): the default N = 4, tau = 10 ns, and N = 7, tau = 25 ns
    "sim_crrc":      ("core", ["USE_SHAPER_CRRC"], "hits_tb_golden_crrc.vcd"),
    "sim_crrc_n7":   ("core", ["USE_SHAPER_CRRC", "USE_CRRC_N=7", "USE_CRRC_TAU_PS=25000"],
                      "hits_tb_golden_crrc_n7.vcd"),
    "sim_phase_crrc":  ("core", ["USE_SHAPER_CRRC", "USE_PHASE0=8"], "hits_tb_golden_phase_crrc.vcd"),
    "sim_jitter_crrc": ("core", ["USE_SHAPER_CRRC", "USE_PHASE_SIGMA_PS=1000"],
                        "hits_tb_golden_jitter_crrc.vcd"),
    "sim_lar":       ("core", ["USE_SHAPER_LAR"], "hits_tb_golden_lar.vcd"),
    "sim_lar_fcal1": ("core", ["USE_SHAPER_LAR", 'USE_LAR_REGION="FCal_1"'], "hits_tb_golden_lar_fcal1.vcd"),
    "sim_phase_lar":  ("core", ["USE_SHAPER_LAR", "USE_PHASE0=8"], "hits_tb_golden_phase_lar.vcd"),
    "sim_jitter_lar": ("core", ["USE_SHAPER_LAR", "USE_PHASE_SIGMA_PS=1000"],
                       "hits_tb_golden_jitter_lar.vcd"),
    # the configuration bus: memories loaded and scalars set through the bus equal to a
    # hits built with them (2026-10-21)
    "bus":           ("bus", [], "hits_config_tb_golden.vcd"),
    # the fixed phase by one loaded set of coefficients (2026-10-21), FENICS and CSA
    "bus_phase":     ("bus", ["TB_PHASE"], "hits_config_tb_golden_phase.vcd"),
    "bus_phase_csa": ("bus", ["TB_PHASE", "USE_SHAPER_CSA_CR4RC"], "hits_config_tb_golden_phase_csa.vcd"),
    # the jitter on the CSA shaper, its tables loaded through the bus
    "bus_jitter":    ("bus", ["TB_JITTER", "USE_SHAPER_CSA_CR4RC"], "hits_config_tb_golden_jitter.vcd"),
    # the same loading made through the SAPHO adapter, hits_sapho (2026-10-29, issue #14)
    "bus_sapho":     ("bus", ["TB_SAPHO"], "hits_config_tb_golden_sapho.vcd"),
    # the PZC of the board with the ARM (M_FACTOR 1935, symmetric accumulator correction,
    # no divergence reset; issue #50), checked bit for bit against a cycle model of the
    # module when the golden was made (2026-12-11)
    "pzc":           ("reconstruction", [], "pzc_tb_golden.vcd"),
    # the same PZC built for a filling scheme with only gaps of 31 BC (COLLISION_TYPE
    # "hllhc", BT_NUM 8; issue #67), checked against the same model (2026-12-28)
    "pzc_31_gaps":   ("reconstruction", ["TB_31_GAPS"], "pzc_tb_golden_31_gaps.vcd"),
}

# Goldens that must NEVER change: sha256 of the file with LF line endings.
# The paper build is the simulator outputs of tag paper-jsen-2026 delayed
# exactly one cycle (the testbench reset fix of 9dc32b2), checked signal by
# signal on 2026-09-28. A
# change of the RTL that alters it fails here even if someone regenerated the
# golden; changing this hash is a decision about the paper, not a fix.
FROZEN = {
    "hits_tb_golden_paper.vcd":
        # 2026-10-18: the testbench module and three of its localparams were renamed
        # (simulador_tb -> hits_tb, ORBITA -> ORBIT, N_ORBITAS -> N_ORBITS, N_CICLOS ->
        # N_CYCLES). The new file is the old one (c0a38647...) with only those names
        # changed, checked with the comparison of compare_vcd.py; every value is the same.
        "62ea349f7f7e656b00e11fe78104a71d8456354c758331c4c425ecc96aa82c85",
    # The build of the revised paper (tag paper-jsen-2026-r1, release 1.0.0), frozen
    # on 2026-11-04: every number of the revision comes from this golden.
    "hits_tb_golden_paper_r1.vcd":
        "54febb402ac7ea3d08319278365ade84867828171a5617d136a581999efe023a",
}

# where a choice can be left on by hand; the builds pass their own macros
# with -D, so every one of these must be committed with the lines commented
CHOICES = ("rtl/hits.v",)

# builds run serially and every artifact is deleted before and after each one
# (a stale tb.vvp once produced a false OK, 2026-07-21)
VVP_NAME = "tb_regress.vvp"

ERROR_RE = re.compile(r"(?i)\berror\b|unable to open|vvp: can't", re.M)
ACTIVE_DEFINE_RE = re.compile(r"^\s*`define\b", re.M)
VVP_ATTEMPTS = 3          # the run plus two retries


def check_frozen():
    import hashlib
    used = {golden for _, _, golden in BUILDS.values()}
    for name, h in FROZEN.items():
        # a frozen golden no build compares against would protect nothing
        if name not in used:
            sys.exit("regress: no build compares against the FROZEN golden %s. "
                     "Restore its build in BUILDS." % name)
        with open(os.path.join(GOLDENS, name), "rb") as f:
            # line endings normalized: a Windows checkout (autocrlf) gives CRLF,
            # the CI (Linux) gives LF, and the golden is the same
            if hashlib.sha256(f.read().replace(b"\r\n", b"\n")).hexdigest() != h:
                sys.exit("regress: the FROZEN golden %s changed (the HITS of the paper). "
                         "Restore it from git; it is never regenerated." % name)


def check_choices():
    """A `define left active in one of CHOICES would be added to every build."""
    active = []
    for rel in CHOICES:
        with open(os.path.join(ROOT, *rel.split("/")), encoding="utf-8") as f:
            active += ["%s: %s" % (rel, l.strip()) for l in f
                       if ACTIVE_DEFINE_RE.match(l)]
    if active:
        sys.exit("regress: a choice is active (%s).\nComment the line out before running "
                 "the regression or committing: each build passes its own "
                 "macros." % "; ".join(active))


def sources(project):
    folder, tb, _, _, patterns = PROJECTS[project]
    found_all = []
    for pattern in patterns:
        found = sorted(glob.glob(os.path.join(ROOT, *pattern.split("/"))))
        if not found:
            sys.exit("regress: no source matches %s" % pattern)
        found_all += found
    return found_all + [os.path.join(folder, tb)]


def artifacts(project):
    folder, _, _, vcd, _ = PROJECTS[project]
    return os.path.join(folder, vcd), os.path.join(folder, VVP_NAME)


def clean(project):
    for f in artifacts(project):
        if os.path.exists(f):
            os.remove(f)


def simulate(project, defines):
    """Builds and runs one configuration. Returns (error or None, retries)."""
    folder, _, top, _, _ = PROJECTS[project]
    VCD, VVP = artifacts(project)
    clean(project)
    cmd = ["iverilog", "-s", top, "-o", VVP]
    cmd += ["-D%s" % d for d in defines]
    cmd += sources(project)
    r = subprocess.run(cmd, cwd=folder, capture_output=True, text=True)
    if r.returncode != 0:
        return "iverilog failed:\n" + (r.stdout + r.stderr)[-2000:], 0

    for attempt in range(VVP_ATTEMPTS):
        if os.path.exists(VCD):
            os.remove(VCD)
        r = subprocess.run(["vvp", VVP], cwd=folder, capture_output=True, text=True)
        output = r.stdout + r.stderr
        m = ERROR_RE.search(output)
        if m:
            return ("error during simulation (a matching golden does not excuse it): %r"
                    % m.group(0)), attempt
        if r.returncode == 0:
            break
        # died without saying why: retry (TODO 15 of yanc); with an error
        # message it would have returned above
    else:
        return ("vvp died %d times in a row (exit code %d), with no message"
                % (VVP_ATTEMPTS, r.returncode)), VVP_ATTEMPTS - 1

    if not os.path.exists(VCD):
        return "the simulation wrote no VCD", attempt
    return None, attempt


def run(project, defines, golden):
    error, retries = simulate(project, defines)
    if error:
        clean(project)
        return error, retries
    VCD, _ = artifacts(project)
    r = subprocess.run([sys.executable, os.path.join(VERIF, "compare_vcd.py"),
                        VCD, os.path.join(GOLDENS, golden)],
                       capture_output=True, text=True)
    clean(project)
    if r.returncode != 0:
        return "different from the golden:\n" + (r.stdout + r.stderr)[-2000:], retries
    return None, retries


def create(names):
    for name in names:
        project, defines, golden = BUILDS[name]
        target = os.path.join(GOLDENS, golden)
        if os.path.exists(target):
            sys.exit("regress: %s exists; an existing golden changes only by hand, "
                     "in review" % golden)
        error, _ = simulate(project, defines)
        if error:
            clean(project)
            sys.exit("regress: %s not created, the run failed: %s" % (golden, error))
        shutil.move(artifacts(project)[0], target)
        clean(project)
        print("[CREATED] %-13s %s" % (name, golden))


def main():
    args = sys.argv[1:]
    create_mode = "--create" in args
    requested = [a for a in args if a != "--create"] or list(BUILDS)
    unknown = [p for p in requested if p not in BUILDS]
    if unknown:
        sys.exit("regress: unknown builds %s (valid: %s)"
                 % (unknown, ", ".join(BUILDS)))
    check_choices()
    check_frozen()
    if create_mode:
        create(requested)
        return

    failed, retried = [], []
    for name in requested:
        group, defines, golden = BUILDS[name]
        reason, retries = run(group, defines, golden)
        if retries:
            retried.append("%s (%dx)" % (name, retries))
        if reason:
            print("[FAILED] %-13s %-14s %s" % (name, group, reason))
            failed.append((name, group))
        else:
            print("[OK]     %-13s %-14s bit-identical to %s" % (name, group, golden))

    print("-" * 60)
    if retried:
        print("vvp run again (died with no message, short of memory?): %s"
              % ", ".join(retried))
    if failed:
        groups = {g for _, g in failed}
        if "core" in groups:
            print("THE CORE changed (rtl/): a build of HITS alone failed, "
                  "which only goes up to the ADC quantization.")
        elif groups == {"bus"}:
            print("Only builds of the configuration bus failed: the core is intact, "
                  "hits, hits_cfg or their testbench changed.")
        elif groups == {"reconstruction"}:
            print("Only builds of the PZC failed: the simulator is intact, "
                  "pzc_ped_track.v or its testbench changed.")
        print("regression: %d/%d builds FAILED: %s"
              % (len(failed), len(requested), ", ".join(n for n, _ in failed)))
        sys.exit(1)
    print("regression: %d/%d builds bit-identical to their goldens" %
          (len(requested), len(requested)))


if __name__ == "__main__":
    main()
