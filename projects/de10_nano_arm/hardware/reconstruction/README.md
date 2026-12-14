# Reconstruction techniques of the board with the ARM

**Nothing in this folder is part of the HITS simulator.** The simulator is
`rtl/` and ends at the digitized ADC sample `shaper_clip`. These are the
energy-reconstruction techniques that the board with the ARM
(`projects/de10_nano_arm/`) builds after the simulator, plus the wrapper
that joins the two. They live inside the board project because that project is
their only user; until 2026-10-21 they were `reconstruction/` at the root of the
repository.

```
hits_reco.v    wrapper: simulator core (rtl/) + ONE technique, chosen by macro
pzc/                       pole-zero cancellation + pedestal tracking (built when no macro is set)
  pzc_ped_track.v
baseline_estimator/        adaptive baseline estimator (USE_BASELINE_EST)
  baseline_estimator.v
  anchor_generator.v         anchors derived from the bunch-train mask
  recip.mem                reciprocal ROM (depends on the mask)
```

⚠️ **Only the PZC is simulated**, alone: the regression build `pzc`
(`verification/testbenches/pzc_tb.v`, golden `pzc_tb_golden.vcd`, since
2026-12-11) drives `pzc_ped_track.v` with a synthetic input. The wrapper and the
estimator are not simulated: the testbench of the wrapper
(`projects/hits_reco/aurora/`) and the four builds that checked it (`pzc`,
`pzc_legacy`, `pzc_csa_cr4rc`, `est`, the first with another testbench than
today's `pzc`) left the repository on 2026-10-21. To recover them:

```
git checkout last-with-reconstruction -- projects/hits_reco/aurora verification/hits_reco_tb_golden_*.vcd
```

The testbench there compiles `../../../reconstruction/`; point it at this folder.

## The wrapper

`hits_reco.v` instantiates the simulator core and exactly one technique,
selected at synthesis time by a macro (see its header). Whatever the technique,
its result goes out on `pzc_out` and its baseline estimate on `pedestal_out`,
so the board top does not change between techniques.

The module keeps the name `hits_reco` even though it no longer holds only the
PZC: the board top (`de10_nano_soc_ghrd.v`) instantiates it by that name, and
the SignalTap assignments in the `.qsf` and in `stp1.stp` refer to its
hierarchy (`hits_reco:sim|...`).

⚠️ The techniques do not share an output scale. The PZC delivers a gain of
`PZC_M_FACTOR+1` = 1936, the estimator delivers ADC counts. Divide before
comparing them.

## The PZC

`pzc_ped_track.v` cancels the slow pole of the AC coupling with an integrator,
`io_out = (M+1)*(in-ped) + accumulator`, and works on its baseline only inside
long gaps of the bunch train (the mask low for `BT_NUM` = 16 samples):

- `M_FACTOR` = 1935 puts the zero on the dominant slow pole of the FENICS shaper,
  48.4 µs (89 % of the slow area of the 14-pole fit in `shaper_fenics.v`; the
  other slow pole, 16.6 µs, carries 11 %). Until 2026-12 the board used 454.
- Accumulator correction: every 16 gap samples (`K_CORR`) the mean of `io_out`
  over them is taken out of the accumulator. All the samples count, of either
  sign. Until 2026-12 only the negative ones counted, and with noise alone that
  pushed the output up at every correction.
- Pedestal tracking (issue #52, since 2026-12-13): the pedestal register has
  4 fraction bits (`PED_FRAC`). At every accumulator correction it moves by the
  mean that the correction takes out shifted right by 13 bits (the bits of M + 1
  plus `PED_GAIN_SHIFT` = 2), rounded to 1/16 ADC. That is the mean over M + 1
  times g = 1936/8192 = 0.236, with a shift and no divider: an error d in the register adds
  d(M + 1) to `io_out` at each sample, so that mean is about d times the samples
  since the previous correction. The register starts at 0 after the reset. The
  arithmetic runs on 1/16 ADC; `io_out` keeps the scale of before (gain M + 1,
  rounded) and the `pedestal` port is the register rounded. Until 2026-12-13 the
  pedestal stepped by ±1 ADC when `io_out` drifted by more than 65 over 13 gap
  samples (`PED_CORR`), a threshold that the noise alone crossed (65 in `io_out`
  is 1/30 ADC at the input), so the register wandered ±3 ADC around the mean.
- There is no divergence reset. Until 2026-12 the module reset the accumulator
  when `io_out` jumped by more than 1000 between two gaps; that threshold is in
  units of `io_out` (gain M+1), below the noise, and fired on noise alone.

The three changes are issue #50. With a synthetic noise-only input (pedestal
100 ADC) the baseline at the start of the orbit went from +1.2 ADC (σ = 2.1 ADC)
and +2.7 ADC (σ = 6.4 ADC) to +0.04 and +0.19. The module is checked bit for bit
against a cycle-by-cycle model outside this repository, on the synthetic input
of the build `pzc` among others; that build keeps it from changing unnoticed.

Since issue #52 the cycle-by-cycle model is in this repository,
`verification/pzc_model.py`: it checks `io_out` and `pedestal` of the build `pzc`
bit for bit (its header says how to run it). On that input the baseline in the
gap at the end of each orbit is +0.02 to +0.53 ADC over the 6 orbits, against
+0.77 to +1.11 ADC (and +9.7 in the first orbit) with the tracking of before.
The register climbs from 0 towards the input pedestal over several orbits while
the accumulator holds the baseline: 42, 59 and 71 ADC after the first three
orbits with the input at 100 ADC. On the DE10-Nano (the module alone, Quartus
23.1, slow 100 °C corner) it takes 151 ALMs, 170 registers and 1 DSP block at
78.1 MHz, against 211 ALMs, 300 registers and 2 DSP blocks at 61.0 MHz before.

## Quartus

`DE10_NANO_SoC_GHRD.qsf` lists the files of this folder one by one, with their
paths (`reconstruction/hits_reco.v` and `reconstruction/<technique>/<file>`, as
`VERILOG_FILE`; the estimator's `recip.mem` also as `MIF_FILE`), and has one
`SEARCH_PATH` per technique (`reconstruction/<technique>`): a memory read by a
bare name, as the estimator's `$readmemh("recip.mem")`, is resolved through it
(checked with Quartus Prime Lite 24.1, 2026-09-25). A new technique gets its own
folder here, its files and its `SEARCH_PATH` in the `.qsf`, and a branch of its own in the wrapper's
`` `ifdef USE_BASELINE_EST `` / `` `else `` chain, under a macro of its own.
