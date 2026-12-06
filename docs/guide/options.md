# Build options

Every choice of HITS is made when the design is built: a parameter of
`hits` or a macro. The values that the configuration bus changes at run time
(the occupancy, the pedestal, the hit options, the jitter and the contents of
the memories) start from these choices
([Configuring HITS at run time](configuring.md)). With nothing set you get the default simulator, which
is the configuration this manual describes unless it says otherwise: the xoshiro
generator, the segmented energy spectrum, the FENICS pulse shape at its nominal
phase, Gaussian noise with σ = 4 ADC counts and a rounding ADC.

Table 1 lists the choices. [Parameters and macros](../reference/parameters.md)
gives every parameter with its default.

Table 1: the build options.

| Choice | Options | How to choose | Default |
|---|---|---|---|
| Random generator | `"xoshiro"`, `"round_robin"`, `"leap"` | parameter `RNG_TYPE` | `"xoshiro"` |
| Pulse shape | FENICS, CSA + CR-4RC, CR-RC^n, LAr (15 regions), legacy | macro `USE_SHAPER_CSA_CR4RC`, `USE_SHAPER_CRRC` (parameters `CRRC_N`, `CRRC_TAU_PS`), `USE_SHAPER_LAR` (parameter `LAR_REGION`) or `USE_SHAPER_LEGACY` | FENICS |
| Pulse phase | fixed phase, jitter per hit | parameters `PHASE0`, `SIGMA_PS` | none |
| Energy spectrum | segmented inverse CDF (any spectrum in its ROM), three tables | parameter `MEM_SEG`; macro `USE_ENERGY_TABLES` | segmented, `energy_seg_default.mif` |
| Noise | Gaussian σ = 4, tables σ = 4, tables σ = 8 | macro `USE_NOISE_TABLES` or `USE_NOISE_SIGMA8` | Gaussian σ = 4 |
| ADC quantization | round to nearest, truncate | macro `USE_ADC_FLOOR` | round |
| CSA + CR-4RC pipeline | on, off | macro `USE_SHAPER_NO_PIPE` | on |
| Occupancy bypass | a hit on every filled crossing | parameter `OCC_BYPASS`; register `MODE` | no bypass |
| Bunch-train mask | on, off | parameter `BUNCH_TRAIN_ACTIVE`; register `MODE` | on |
| Occupancy, pedestal | any value | parameters `OCCUPANCY_INIT`, `PEDESTAL_INIT`; registers `OCCUPANCY`, `PEDESTAL` | 0, 0 |

## Setting a macro or a parameter

A macro is passed to the tool, or set by removing the comment from its
`` `define `` line at the top of `rtl/hits.v` (the lines ship
commented, so a macro passed to the tool always wins):

```sh
iverilog -DUSE_SHAPER_CSA_CR4RC ...                                  # Icarus Verilog
```

```tcl
# Quartus, in the .qsf
set_global_assignment -name VERILOG_MACRO "USE_SHAPER_CSA_CR4RC=1"
# Vivado
synth_design -verilog_define USE_SHAPER_CSA_CR4RC
```

A parameter is set where `hits` is instantiated, or by the tool on the
top module:

```verilog
hits #(.SIGMA_PS(1000), .PHASE0(8)) sim ( ... );
```

```text
# Quartus, in the .qsf
set_parameter -name SIGMA_PS 1000
# Vivado
synth_design -generic {SIGMA_PS=1000}
```

The example testbench turns some macros into parameters, so that a single
command line chooses everything: `-DUSE_RNG_ROUND_ROBIN`, `-DUSE_RNG_LEAP`,
`-DUSE_ENERGY_LORENZETTI`, `-DUSE_PHASE0=<n>` and `-DUSE_PHASE_SIGMA_PS=<ps>`.

## Random generator

`RNG_TYPE` selects the generator of every stage. Table 2 compares them; the
statistical test is PractRand on the 10-bit words the stages used when the
comparison was made (2026-09-29).

Table 2: the random generators.

| `RNG_TYPE` | What it is | PractRand |
|---|---|---|
| `"xoshiro"` | xoshiro128**: a 128-bit xor, shift and rotate engine with a non-linear output scrambler | passes to 64 GB |
| `"round_robin"` | a bank of 7 LFSRs read in turn, the generator of the SBCCI 2025 paper; two reads of one LFSR share 3 of 10 bits, which shows as a lag-7 autocorrelation of +0.009 in `energy_out` | fails at 1 MB |
| `"leap"` | one LFSR advanced W steps per clock; the cheapest, but linear | fails at 1 MB |

The three were checked in the simulator over 713 000 cycles: hit rates against
the occupancy, and the energy and noise distributions against the ones their
tables define. Only xoshiro passes a full test battery. The segmented energy
spectrum and the Gaussian noise need xoshiro; with the other generators those
stages use their tables.

The xoshiro seeds are the parameters `XO_SEED_HIT`, `XO_SEED_ENERGY` and
`XO_SEED_NOISE` (and `XO_SEED_PHASE` for the jitter). The defaults are one seed
and its jumps of 2^64 and 2 × 2^64 steps. Several channels in one design must not
share streams: `python rtl/components/random/xoshiro_jump.py channels C` prints the four
seeds of each of C channels, and checks the jump constants against the
transition matrix of the generator.

## Pulse shape

Each shaper reproduces the pulse of one front end, sampled at the rate of the
readout, with the
peak of a pulse equal to its energy. Table 3 describes the five.

Table 3: the pulse shapes.

| Shaper | Selected by | Pulse | Latency |
|---|---|---|---|
| `shaper_fenics.v` | default | the FENICS front end of the Phase-II upgrade: its testbeam pulse, fitted with a 14-pole transfer function; FIR head of 13 taps and 5 IIR sections; shape error 0.026% of the peak; zero DC gain imposed | 7 cycles |
| `shaper_csa_cr4rc.v` | `USE_SHAPER_CSA_CR4RC` | the generic pulse of the papers of the group: bi-exponential detector pulse, charge-sensitive amplifier (CSA) with a 51 ns feedback pole, unbuffered CR-4RC shaper with a 500 µs CR and four 5 ns RC stages; peak at 60.1 ns, full width at half maximum 114 ns; shape error 1e-7 of the peak | 5 cycles (1 with `USE_SHAPER_NO_PIPE`) |
| `shaper_crrc.v` | `USE_SHAPER_CRRC` | the unipolar CR-RC^n family, h(t) = (t/nτ)^n e^(n(1 − t/nτ)), peak 1 at nτ, no undershoot; the order n (`CRRC_N`, 1 to 10) and τ (`CRRC_TAU_PS`, 1 to 200 ns) are chosen before synthesis, default n = 4, τ = 10 ns (peak at 40 ns, full width at half maximum 47 ns); one sample falls on the peak; n + 1 RC stages sampled exactly (an IIR of order n + 1); error against the exact pulse below 3e-3 ADC counts up to τ = 25 ns, 5e-3 up to 100 ns, 2e-2 at n = 10, τ = 200 ns; the cost grows with n and τ (Table 4); phase and jitter through `shaper_crrc_phase.v` | 5 cycles |
| `shaper_lar.v` | `USE_SHAPER_LAR` | the ATLAS liquid-argon pulse of one of 15 regions (`LAR_REGION`, default `EMB_2`): the ring-averaged RTM physics wave of the Lorenzetti generator, zero area, as a 32-tap FIR at 25 ns; sample 2 on the peak; bipolar, undershoot −0.16 to −0.24 (EM, HEC) and −0.50 to −0.60 (FCal); fixed phase and jitter in the same module | 4 cycles |
| `shaper_fenics_legacy.v` | `USE_SHAPER_LEGACY` | the shaper HITS was born with: parallel IIR sections at a 2^10 scale, an older approximation of the FENICS response; over a long run its baseline settles about 5 ADC counts below the pedestal | 2 cycles |

Latency is the delay from `event_bt` to `shaper_out`; it shifts the pulse train
and does not change it. Two shapers at once stop the compilation with an
`Unknown module type: ERROR_two_shapers_...` that names them.

The CR-RC^n shaper takes its order and τ from two parameters of `hits` (or
`hits_core`), `CRRC_N` and `CRRC_TAU_PS`, set before synthesis. Out of range,
the compilation stops with an `ERROR_shaper_crrc_...` that names the parameter.
For n = 7 and τ = 25 ns in Quartus:

```tcl
set_global_assignment -name VERILOG_MACRO "USE_SHAPER_CRRC=1"
set_parameter -name CRRC_N 7
set_parameter -name CRRC_TAU_PS 25000
```

With the example testbench, `-DUSE_SHAPER_CRRC -DUSE_CRRC_N=7
-DUSE_CRRC_TAU_PS=25000` does the same.

The pulse of this family has no undershoot, so the sum of its samples is not
zero: the baseline rises with the occupancy by the mean energy per crossing
times that sum (2.0 for n = 4, τ = 10 ns; 64 for n = 10, τ = 200 ns), and the
pedestal and the ADC range need room for it.

The coefficients and the widths come from n and τ, and so does the cost: the
loop has (n + 1)(n + 2)/2 products and the output n + 1, each one DSP block
while the state has 27 bits or fewer (up to τ = 25 ns). Table 4 gives the
shaper alone on the DE10-Nano (Cyclone V 5CSEBA6U23I7, Quartus 23.1, slow
100 °C corner); the rest of HITS takes 23 DSP blocks with FENICS.

Table 4: the cost of the CR-RC^n shaper alone.

| n | τ | ALMs | DSP blocks | Fmax |
|---|---|---|---|---|
| 4 | 10 ns | 310 | 20 | 84.8 MHz |
| 7 | 25 ns | 486 | 37 | 77.2 MHz |
| 10 | 10 ns | 888 | 67 | 73.1 MHz |
| 4 | 100 ns | 734 | 48 | 49.1 MHz |

## The LAr pulses

The LAr shaper reproduces the physics pulse of the ATLAS liquid-argon calorimeter,
one region at a time. There are 15 regions: EMB_PS, EMB_1 to EMB_3, EMEC_PS, EMEC_1 to EMEC_3, HEC_0 to HEC_3, FCal_1 to FCal_3. The region is the
parameter `LAR_REGION` of `hits` (or `hits_core`), set before synthesis; the default
is `EMB_2`, and any other name stops the compilation with
`ERROR_LAR_REGION_is_not_one_of_the_15_regions`. For FCal_1 in Quartus:

```tcl
set_global_assignment -name VERILOG_MACRO "USE_SHAPER_LAR=1"
set_parameter -name LAR_REGION FCal_1
```

With the example testbench, `-DUSE_SHAPER_LAR -DUSE_LAR_REGION=\"FCal_1\"` does
the same.

Each region's pulse is the pulse of the Lorenzetti free-running generator for one
ring of |η|: the average of the RTM physics waves of the cells of the ring, as the LAr
calibration publishes them in the ATLAS conditions database (run 520451, high gain),
with zero area, every 0.5 ns up to about 790 ns. It is not a model: there is no
transfer function behind it, so the shaper is a 32-tap FIR at 25 ns, and its 64 phases
are tables computed from the wave. `rtl/components/shaper/lar/README.md` says which
ring each region takes, where the waves come from, and what each table holds.

The table of the region holds the 32 samples of each of the 64 phases, read from the
wave by linear interpolation. At the nominal phase, sample 2 falls on the
peak. The error of the table against the wave is below 2.5e-4 of the peak, the
difference between a linear and a cubic interpolation of the 0.5 ns grid. The head
that falls before the first sample and the tail that the window cuts are below
6.3e-4 in EM and HEC, and up to 6.3e-3 in the FCal, whose wave sits at about 0.6% of
the peak at both ends after the area is made zero. The pulse is bipolar: the
undershoot is −0.16 to −0.24 of the peak in EM and HEC, −0.50 to −0.60 in the FCal.
The sum of the samples is between −0.006 and 0.023 in every region.

The cost is the same in every region and with or without a phase: on the DE10-Nano
(shaper alone, the same conditions as Table 4) 593 ALMs, 32 DSP blocks (the 32
products of a hit) and 15 M10K (the table, 64 lines of 576 bits), at 121 MHz.

## Pulse phase

A shaper reproduces the pulse sampled at one phase relative to the bunch
crossing: 1.4128 ns for FENICS, 10.1 ns for CSA + CR-4RC, and for CR-RC^n the
phase n τ mod 25 ns that puts one sample on the peak, and for LAr the phase that
puts sample 2 on the peak. Two parameters move it, for these four shapers:

- `PHASE0` shifts every pulse of the channel by `PHASE0`/64 of the sampling
  period. It takes −32 to 31, so from half a period early to 31/64 of a period
  late; positive means the pulse arrives later.
- `SIGMA_PS` adds to each hit its own delay, drawn from a Gaussian of zero mean
  and standard deviation `SIGMA_PS` picoseconds, from 0 to 12500. The Gaussian
  has no cut: it follows the true tail out to 6.34 σ. A delay past the end of the
  table (half a period on either side of the nominal phase) saturates there.

The two add: with both set, each pulse is centered on `PHASE0` and jitters
around it. The phase moves in steps of 1/64 of the sampling period: with `SIGMA_PS` = 0 every
pulse sits exactly on the step `PHASE0`, and with jitter the drawn delay is
rounded to the nearest step, which makes σ about 0.6% larger when it is 2.5
steps.

The pulse and the phase are defined in samples, so at another clock frequency
both scale together. `SIGMA_PS` alone is a time: it is converted to steps for
the sampling period the pulse shapes were designed for, which the header of each
shaper gives.

With both at 0, the default, the shaper is the one described in Table 3, bit for
bit and at the same cost. Otherwise the shaper is its phase version,
`shaper_fenics_phase.v` or `shaper_csa_cr4rc_phase.v`. It reads, for each
hit, the coefficients of that hit's phase from a table of 64 phases
(`*_phase.mif`): the taps of the FIR head and, in the CSA + CR-4RC shaper, the
input gains of the 51 ns and 41.5 ns sections. The head is in transposed form:
each hit multiplies all the taps of its own phase when it enters, so pulses with
different phases overlap without mixing. At the nominal phase the output equals
the base shaper bit for bit. Compared with the exact pulse shifted by the same
phase, the error is 2e-4 of the peak for FENICS (the precision of FENICS itself) and
1e-7 for CSA + CR-4RC.

The CR-RC^n shaper has its phase version too, `shaper_crrc_phase.v`, but it is
not generated and has no `.mif`: its 64 phases are computed at elaboration from
n and τ, like its other coefficients. A hit of phase φ is an impulse at φ from
its bunch crossing, so it leaves in the n + 1 stages the exact voltages of that
impulse: with φ ≤ 0 it enters on its own sample as e^-a a^j / j!, a = −φ/τ; with
φ > 0 it enters on the next sample, with a = (25 ns − φ)/τ. When the pulse
already starts on the sample before the one where the hit enters, that one
sample is added directly to the output. Each hit carries its own coefficients
into the stages, so pulses of different phases overlap without mixing. Compared
with the exact pulse shifted by the same phase, the error is the same as without
a phase: below 3.2e-3 ADC counts up to τ = 25 ns, 6.6e-3 at n = 10, τ = 200 ns.
Its table is not loaded by the configuration bus (the shape is fixed by n and τ):
a fixed phase changed at run time is the register `PHASE0`.

On the DE10-Nano (shaper alone, the same conditions as Table 4) the phase version
costs, for n = 4, τ = 10 ns, 554 ALMs, 26 DSP blocks and 5 M10K at 76.7 MHz,
against 310 ALMs, 20 DSP blocks and no M10K at 84.8 MHz without it; for n = 7,
τ = 25 ns, 888 ALMs, 46 DSP blocks and 7 M10K at 76.7 MHz; for n = 10, τ = 10 ns,
1404 ALMs, 79 DSP blocks and 9 M10K at 70.9 MHz. The path that limits it goes
from the table of phases, through the products of the hit, to the stages.

The LAr shaper has one module, `shaper_lar.v`, with and without a phase. Its FIR is
transposed and reads the 32 taps of every hit from the table of the region, at the
index 32 + `PHASE0` or the draw of the jitter, so pulses of different phases
overlap without mixing. The error against the wave shifted by the same
phase is the one of its table, below 2.5e-4 of the peak. The table is not loaded by
the configuration bus; the register `PHASE0` sets the fixed phase at run time, with
or without the jitter.

The jitter draw is a xoshiro generator of its own (`XO_SEED_PHASE`, the long
jump of 2^96 steps of `XO_SEED_HIT`) through the same Gaussian as the noise.
It takes the Gaussian before the rounding of the noise output to 2^-5 ADC, so
the boundaries between phase steps fall where a continuous Gaussian puts them:
within ±2σ, the probability of each step is within 0.01% of the Gaussian's
(σ = 1 and 3 ns, counted over every value of the generator). Until 2026-10-28
the draw took the rounded noise, z in steps of 1/128, and the steps differed
from the Gaussian by up to 1.9% (σ = 1 ns) and 4.2% (σ = 3 ns).
The legacy shaper has no phase, nor does CSA + CR-4RC with `USE_SHAPER_NO_PIPE`;
both stop the compilation if a phase is set.

The phase costs resources: a ROM of 64 words and one multiplier per coefficient
(see [Using the core in your design](integrating.md#resources)).

## Energy spectrum

The energy ROM is the spectrum. `MEM_SEG` names the ROM of the segmented
inverse CDF; a ROM is generated for a spectrum, and two come with HITS:

- `energy_seg_default.mif`: a placeholder spectrum, mean 34 ADC counts, 99%
  below 156;
- `energy_seg_lorenzetti.mif`: the energy per bunch crossing of the hottest cell
  of the hadronic barrel in the public Lorenzetti simulator, 200 interactions per
  crossing, 3 ADC counts per MeV of visible energy; mean 9.5 ADC counts per
  crossing, with a deposit in 65530 of 65536 crossings.

The ROM holds the spectrum of the crossings that have a deposit; the occupancy
carries the probability of a deposit. The Lorenzetti spectrum is used with
`occupancy` = 65530, that probability (65530/65536, 99.991%).

`USE_ENERGY_TABLES` selects the three-table inverse CDF of the first paper
(`energy_icdf_paper_0..2.mif`): a staircase of about 3000 values that stops
resolving the tail below about 1e-6.

## Noise

The default noise is a Gaussian with σ = 4 ADC counts, from a segmented inverse
CDF (`noise_gauss.v`, ROM `noise_gauss_s4.mif`), correct out to 6.34 σ.
`USE_NOISE_TABLES` selects the three-table inverse CDF with σ = 4; its tail stops
at 6.48 σ with 120 times too much probability above 6 σ. `USE_NOISE_SIGMA8`
selects the tables with σ = 8, the noise of the first paper.

## ADC

The ADC adds the pedestal, rounds to the nearest count and saturates to 0..4095.
`USE_ADC_FLOOR` truncates instead, as the first paper did; truncation reads half
a count low on average.

## Occupancy

The occupancy is a 16-bit register of the bus, `OCCUPANCY`, that starts at
`OCCUPANCY_INIT`: the hit probability is `OCCUPANCY`/65536 in each filled bunch
crossing. `OCC_BYPASS` = 1 makes every
filled bunch crossing a hit. `BUNCH_TRAIN_ACTIVE` = 0 turns the mask off, so
every bunch crossing is filled.
