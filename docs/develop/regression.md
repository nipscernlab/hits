# The regression

Every change to the RTL must keep the output of the testbenches identical, bit
for bit, to a stored waveform: the golden of each build. A build is a testbench
and a set of macros. One command runs every build from the root of the
repository:

```sh
python verification/regress.py            # exit 0: every build identical to its golden
python verification/regress.py sim paper  # a subset
```

It needs Python 3 and Icarus Verilog. It is run with Python 3.13 and Icarus
Verilog 13.0 on the maintainer's machine, and with Icarus Verilog 12.0 in CI, the
package of Ubuntu 24.04, to which the workflows are pinned: both give the same
goldens. It also fails on any error of Icarus Verilog or `vvp`, including a memory file
that `$readmemb` could not open, even when the waveform matches: a golden taken
from a broken run would otherwise bless it.

## The builds

The builds come in three groups. The `core` builds compile only `rtl/` and the
testbench of the simulator alone, and stop at the ADC sample. The `bus` builds
test the configuration bus ([The configuration bus](config-bus.md)): the
testbench loads through the bus, into a `hits` whose memories start with
every bit at 1, the configuration a `hits_core` next to it gets as constants,
checks every memory word and register, and compares the outputs of the two on
every cycle; any difference prints an error. The `reconstruction` build compiles
only the PZC of the board with the ARM
(`projects/de10_nano_arm/hardware/reconstruction/pzc/pzc_ped_track.v`) and its
testbench `pzc_tb.v`, which makes a synthetic input with integers only: a
bunch-train mask, pedestal, noise and AC-coupled pulses (issue #50). Table 1
lists the builds.

Table 1: the builds of the regression and their goldens (in `verification/goldens/`).

| Build | Group | Macros | Golden |
|---|---|---|---|
| `sim` | core | none (xoshiro, FENICS, segmented energy, Gaussian σ = 4) | `hits_tb_golden.vcd` |
| `sim_legacy` | core | `USE_SHAPER_LEGACY` | `hits_tb_golden_legacy.vcd` |
| `sim_csa_cr4rc` | core | `USE_SHAPER_CSA_CR4RC` | `hits_tb_golden_csa_cr4rc.vcd` |
| `sim_noise_tables` | core | `USE_NOISE_TABLES` | `hits_tb_golden_noise_tables.vcd` |
| `sim_energy_tables` | core | `USE_ENERGY_TABLES` | `hits_tb_golden_energy_tables.vcd` |
| `sim_round_robin` | core | `USE_RNG_ROUND_ROBIN` | `hits_tb_golden_round_robin.vcd` |
| `sim_round_robin_legacy` | core | `USE_RNG_ROUND_ROBIN USE_SHAPER_LEGACY` | `hits_tb_golden_round_robin_legacy.vcd` |
| `paper` | core | `USE_RNG_ROUND_ROBIN USE_SHAPER_CSA_CR4RC USE_NOISE_SIGMA8 USE_ADC_FLOOR USE_SHAPER_NO_PIPE USE_OCC_PAPER` | `hits_tb_golden_paper.vcd` (frozen) |
| `paper_r1` | core | `USE_SHAPER_CSA_CR4RC USE_ENERGY_LORENZETTI` | `hits_tb_golden_paper_r1.vcd` (frozen) |
| `sim_leap` | core | `USE_RNG_LEAP` | `hits_tb_golden_leap.vcd` |
| `sim_leap_legacy` | core | `USE_RNG_LEAP USE_SHAPER_LEGACY` | `hits_tb_golden_leap_legacy.vcd` |
| `sim_leap_csa_cr4rc` | core | `USE_RNG_LEAP USE_SHAPER_CSA_CR4RC` | `hits_tb_golden_leap_csa_cr4rc.vcd` |
| `sim_phase` | core | `USE_PHASE0=8` | `hits_tb_golden_phase.vcd` |
| `sim_jitter` | core | `USE_PHASE_SIGMA_PS=1000` | `hits_tb_golden_jitter.vcd` |
| `sim_phase_csa_cr4rc` | core | `USE_SHAPER_CSA_CR4RC USE_PHASE0=8` | `hits_tb_golden_phase_csa_cr4rc.vcd` |
| `sim_jitter_csa_cr4rc` | core | `USE_SHAPER_CSA_CR4RC USE_PHASE_SIGMA_PS=1000` | `hits_tb_golden_jitter_csa_cr4rc.vcd` |
| `sim_crrc` | core | `USE_SHAPER_CRRC` (n = 4, τ = 10 ns) | `hits_tb_golden_crrc.vcd` |
| `sim_crrc_n7` | core | `USE_SHAPER_CRRC USE_CRRC_N=7 USE_CRRC_TAU_PS=25000` | `hits_tb_golden_crrc_n7.vcd` |
| `sim_phase_crrc` | core | `USE_SHAPER_CRRC USE_PHASE0=8` | `hits_tb_golden_phase_crrc.vcd` |
| `sim_jitter_crrc` | core | `USE_SHAPER_CRRC USE_PHASE_SIGMA_PS=1000` | `hits_tb_golden_jitter_crrc.vcd` |
| `sim_lar` | core | `USE_SHAPER_LAR` (EMB_2) | `hits_tb_golden_lar.vcd` |
| `sim_lar_fcal1` | core | `USE_SHAPER_LAR USE_LAR_REGION="FCal_1"` | `hits_tb_golden_lar_fcal1.vcd` |
| `sim_phase_lar` | core | `USE_SHAPER_LAR USE_PHASE0=8` | `hits_tb_golden_phase_lar.vcd` |
| `sim_jitter_lar` | core | `USE_SHAPER_LAR USE_PHASE_SIGMA_PS=1000` | `hits_tb_golden_jitter_lar.vcd` |
| `bus` | bus | none (FENICS) | `hits_config_tb_golden.vcd` |
| `bus_phase` | bus | `TB_PHASE` (fixed phase +8, FENICS) | `hits_config_tb_golden_phase.vcd` |
| `bus_phase_csa` | bus | `TB_PHASE USE_SHAPER_CSA_CR4RC` | `hits_config_tb_golden_phase_csa.vcd` |
| `bus_jitter` | bus | `TB_JITTER USE_SHAPER_CSA_CR4RC` | `hits_config_tb_golden_jitter.vcd` |
| `bus_sapho` | bus | `TB_SAPHO` (through the SAPHO adapter, FENICS) | `hits_config_tb_golden_sapho.vcd` |
| `pzc` | reconstruction | none (the PZC of the board with the ARM, alone, on a synthetic input) | `pzc_tb_golden.vcd` |

The comparison ignores only what is not behavior: the `$date` and `$version`
blocks, the `RTL_DIR` path of the testbench, and the order of value changes
within one time step.

The goldens of `paper` and `paper_r1` are frozen: `regress.py` keeps their
SHA-256 and fails if a file changes, even if someone regenerated it. Changing
one of those hashes is a decision about a paper, not a fix.

## When it runs

- Before each commit, on your machine, once the hook is enabled
  (`git config core.hooksPath .githooks`). A commit that touches `rtl/`,
  `projects/aurora/`, `verification/` or the reconstruction of the board with the
  ARM (`projects/de10_nano_arm/hardware/reconstruction/`) runs the regression
  first and is refused if it fails. It tests the working tree.
- On every push to `main` and every pull request, in CI
  (`.github/workflows/regression.yml`, check `regression`), followed by the
  simulation of the menu of the DE2-115 (`projects/de2_115_sapho/sim/run.sh`). A
  job of its own runs the check of the gamma online filter
  (`projects/agilex5_gamma_online/sim/run.sh`: the circuit in Verilator against its
  model, bit for bit, with no golden); it does not touch `rtl/` and is not part of
  the regression.
- On every tag `v<version>`, before the release is made
  (`.github/workflows/release.yml`).

A `vvp` that dies without a message, which happens when the machine runs out of
memory, is run again up to twice and listed at the end.

## Changing a golden, adding a build

A change that is meant to alter the output regenerates the goldens it alters, by
hand, in the same commit, and the commit says why the waveform changed. A golden
is evidence only of what it was compared with, so a new or changed golden needs a
check of its own before it is stored: a model that predicts the new output, or a
statistic of it. The goldens of the phase builds, for instance, were checked
against the exact shifted pulse before they were stored.

A new build gets an entry in `BUILDS` of `verification/regress.py` and its
golden from a clean run:

```sh
python verification/regress.py --create <build>
```

`--create` refuses to overwrite a golden that exists.
