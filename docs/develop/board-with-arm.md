# The board with the ARM processor

`projects/de10_nano_arm/` is the project HITS started from: the
DE10-Nano with its hard processor system (HPS), a dual-core ARM processor, built
on the reference design of Terasic. The simulator and a reconstruction technique
run in the FPGA, and the ARM sets the occupancy and the pedestal
while it runs. It is development, not product: it ties the simulator to one
board, to the Platform Designer (Qsys) system of that board and to an operating
system image.

The reconstruction techniques live inside the project, in `hardware/reconstruction/`:
`pzc/` (pole-zero cancellation with pedestal tracking, built when no macro is
set) and `baseline_estimator/` (adaptive baseline estimator, macro
`USE_BASELINE_EST`), joined to the simulator by the wrapper `hits_reco.v`. Both
drive `pzc_out`, on different scales: the pole-zero cancellation carries a gain
of 1936 (`PZC_M_FACTOR` = 1935, the zero on the 48.4 µs pole of the FENICS shaper),
the estimator gives ADC counts. The pole-zero cancellation corrects its accumulator
with the mean of every gap sample and has no divergence reset (issue #50,
December 2026; until then M was 454, the correction counted only negative samples
and a reset fired on noise). The parameter `PZC_COLLISION_TYPE` of the top names
the filling scheme it is built for, and must match the bunch-train mask
(issue #67). The estimator is calibrated for the FENICS
shaper only. The wrapper does not pass `PHASE0` and `SIGMA_PS` on, so the
simulator runs here without a phase. The regression simulates the pole-zero
cancellation alone, on a synthetic input (builds `pzc` and `pzc_31_gaps`, since
December 2026); the
estimator and the wrapper are not simulated since 2026-10-21, and their old
testbench and goldens are at the tag `last-with-reconstruction` (see
`hardware/reconstruction/README.md`).

The project is split in `hardware/` (the Quartus project) and `software/` (the
ARM side). The top is `hardware/de10_nano_soc_ghrd.v`.

## How the ARM configures HITS

The ARM writes the configuration bus of HITS ([The configuration bus](config-bus.md))
through the 32-bit register of the lightweight bridge that the board already had, with
no change to the Platform Designer system (issue #9). Each word carries one write.
Table 1 gives its fields.

Table 1: the word the ARM writes, at the address 0xFF203000.

| Bits | Field | Meaning |
|---|---|---|
| 15 to 0 | `VALUE` | the value of the register |
| 19 to 16 | `ADDRESS` | the register of the bus |
| 20 | `STROBE` | the write happens when it goes from 0 to 1 |
| 31 to 21 | | zero |

A write is two words: the first with `STROBE` = 1, the second equal to it with
`STROBE` = 0, each held for at least 1 µs. Pedestal 146 is `0x00140092`, then
`0x00040092`. The bridge runs at 50 MHz and the simulator at 40 MHz:
`hits_hps_bridge.v` takes the word through a two-flop synchronizer, accepts it only when
two consecutive samples agree, and gives one cycle of `wr` when `STROBE` rises.
`hits_arm_cfg.v` joins it to the registers, `rtl/hits/hits_cfg.v`.

- At power-up the occupancy is 32768 and the pedestal 146.
- KEY0 resets the simulator and not the registers, so what the ARM wrote stays.
- `RUN` = 0 holds the simulator in reset, and `RUN` = 1 restarts it.
- LED7 to LED1 show the bits 15 to 9 of the occupancy.
- Only `CONTROL`, `OCCUPANCY` and `PEDESTAL` have effect: the simulator of this board
  is `hits_reco`, which has no port yet for the mode, the orbit, the phase and the
  vectors.
- Nothing can be read back: the board has no input register for it.

On the PC, `software/hits_config/hits_config.py` makes the writes, running `devmem` on
the board through `ssh`. The testbenches of the two modules are in
`hardware/testbench/`; they are not in the regression, which does not mix the circuit of
`rtl/` with those of the projects. Until 2026-12-26 the register held the occupancy (7
bits) and the pedestal directly.

This path was simulated and compiled, and has not run on the board yet.

## Compiling and loading

The README of the project folder,
[`projects/de10_nano_arm/README.md`](https://github.com/nipscernlab/hits/blob/main/projects/de10_nano_arm/README.md),
is a step-by-step guide to compile the design of today, load it on the board and
check, sample by sample, that it equals the simulation. What it rests on, read
from the image of the card on 2026-10-28:

- U-Boot programs the FPGA from `soc_system.rbf` on the FAT partition of the card,
  before Linux starts; a new design goes there. The boot script `fpga_load` of the
  image writes `/home/root/soc_system.rbf` to `/dev/fpga0`, which on its kernel
  (4.5.0) is a plain file: it never programs the FPGA.
- The `.rbf` is written without compression (7,007,204 bytes), with every MSEL
  switch ON.
- The bitstream on the card was compiled by Quartus Prime Lite 23.1std.1; the guide
  asks for that version.

The bitstream on the card and the prebuilt `.sof` and `.rbf` in
`hardware/output_files/` are those of 2025-06-12 and predate the synchronizer;
compiling the project gives the current design. A compiled bitstream of a recent
commit is in the pre-releases `board-bitstream-v<n>` ([Releases](releases.md)).

The files that Platform Designer, Quartus and the SoC EDS generate are not in git, except the prebuilt
bitstreams in `hardware/output_files/`.
Before the first compilation, generate the HPS system with
`qsys-generate soc_system.qsys --synthesis=VERILOG` in `hardware/`; the README of the folder,
[`projects/de10_nano_arm/README.md`](https://github.com/nipscernlab/hits/blob/main/projects/de10_nano_arm/README.md),
lists every generated file and how to make it.
