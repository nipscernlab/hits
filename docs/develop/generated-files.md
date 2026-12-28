# Generated files

Several files of `rtl/` are produced by a program from a design study. Their
header says so. Editing one by hand breaks the link to the study that justifies
its numbers; the change is made in the generator and the file is generated
again. Table 1 lists them.

Table 1: the generated files of `rtl/components/`.

| File | What it holds | Generated from |
|---|---|---|
| `shaper/shaper_fenics.v` | the FENICS filter: FIR taps and IIR sections in fixed point | the FIR + IIR structure fitted to the FENICS testbeam pulse |
| `shaper/shaper_csa_cr4rc.v` | the CSA + CR-4RC filter | the transfer function of the readout chain of the group's papers |
| `shaper/shaper_fenics_phase.v`, `.mif` | FENICS with its head read from a table of 64 phases | the phase generator, from the base shaper (see below) |
| `shaper/shaper_csa_cr4rc_phase.v`, `.mif` | CSA + CR-4RC with its head and two gains read from a table of 64 phases | the phase generator, from the base shaper (see below) |
| `energy/energy_seg_default.mif`, `energy_seg_lorenzetti.mif` | the segmented inverse CDF of each energy spectrum | integer model of `energy_seg.v`, research on the channel (2026-10) |
| `noise/noise_gauss_s4.mif` | the segmented inverse CDF of the Gaussian noise | research on the electronic noise (2026-10) |
| `shaper/lar/shaper_lar_<region>.mif` | the 64 phases × 32 taps of the LAr pulse of each region | `shaper/lar/make_lar.py`, in this repository, from the waves in `shaper/lar/waves/` (`shaper/lar/README.md`) |
| `random/xoshiro_jump.py` (a script, not generated) | prints the xoshiro seeds of each channel and checks the jumps | in this repository |

The generators and the studies are kept in the research archive of the
laboratory, outside this repository, together with the measurements that
justify each number. The energy and noise tables of the first paper
(`energy_icdf_paper_*.mif`, `noise_s*_icdf*.mif`) come from that paper and are
not generated again.

The LAr tables are the exception: their generator and their inputs, the ring-averaged RTM
waves taken from the Lorenzetti table of public ATLAS conditions, are in `rtl/components/shaper/lar/`,
so `python make_lar.py` there writes them again.

Until 2026-11-30 the FENICS files had other names, and `shaper_fenics_legacy.v`
was `shaper_fenics.v`. Until the generators of the archive write the names and the
headers of today, a file generated again gets both by hand, and its module with
them.

## The phase versions of the shapers

The phase generator builds `*_phase.v` by copying the base shaper and replacing its
FIR head (and, for CSA + CR-4RC, the input gains of two sections) by a table
lookup, and computes the table from the transfer function of the pulse. Before it
writes anything it checks, in Icarus Verilog, that phase 32 (the nominal phase)
gives the output of the base shaper bit for bit on 20 000 random samples, and
that an impulse at other phases matches the exact shifted pulse. If a base
shaper is generated again, this generator has to run again: the phase versions
copy its code.

`shaper_crrc.v` and `shaper_crrc_phase.v` are not generated: they are written by
hand and compute their coefficients, the 64 phases included, at elaboration from
`CRRC_N` and `CRRC_TAU_PS`. A change to the datapath of `shaper_crrc.v` is made
in `shaper_crrc_phase.v` too, and phase 32 of the latter must still give the
former bit for bit.
