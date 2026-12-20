# The gamma online filter on the Agilex 5

A circuit of energy reconstruction that adapts itself to the pile-up while it runs: two FIR filters of M taps, amplitude and phase,
whose weights a SAPHO processor recomputes from the statistics of the samples of the gap of the orbit, where there are no collisions,
and of the peaks of the filled bunches. One channel at 40 MHz, or 8 channels interleaved at 320 MHz with one SAPHO for all. It is an
example of a circuit built around a SAPHO, and it is not part of HITS: nothing in `rtl/` uses it and no build of the regression
compiles it ([issue #55](https://github.com/nipscernlab/hits/issues/55)).

The example comes with one pulse, `EMB_2` of the LAr calorimeter (the ring average of the Lorenzetti generator that
`rtl/components/shaper/lar/waves/` already holds), M = 26 taps.

## The design

**The path of the filters**, one sample per BC: the moving average per class of BCID (`gamma_avrg_cl*`; the class of each BCID comes
from the table of the orbit) gives d = 16 r − the mean of the class, with the mean taken before it is updated; d goes through the delay
line and the two FIRs of M taps (amplitude ya, phase yb), with the weights SAPHO writes in the long gap; the output is zero off the
filled BCs. Nothing of the statistics enters this path.

**The statistics**, which only read d (`gamma_trechos.v`): the gap samples of an orbit are numbered 0 to NG − 1 (NG = 327 for this
orbit). At each request of SAPHO, `toma(0)`, the module waits for the next BCID 0 and, in that orbit, writes into a FIFO of two clocks in
MLAB (`gamma_fifo.v`) the gap samples js to js + 31 and the M − 1 before them (the history of the pairs), then an end word; js goes by 32
and back to 0 after NG, so 11 requests cover an orbit. In the orbit of the request with js = 0 it also sums d (Sp) and d² (Qp) over the
peaks of the filled BCs, the square in logic (the DSP blocks go to the filters). Each sum has the width of the largest value of the model
plus one bit; a sum that leaves it sets a bit, and SAPHO keeps the weights.

**SAPHO** (`tools/gamma_programa.py`, one program per pulse) reads each stretch with `in(0)` (`in(1)` says whether the FIFO is empty),
forms Sd and the products of each sample with the M − 1 before it in the same stretch, exactly (the new sample split in two halves of 10
bits, partial sums flushed into hi 2²⁴ + lo). After 100 turns of 11 requests (1 100 requests, a block) it reads Sp and Qp and computes
the weights in the floating point of SAPHO (1 + 8 + 23 bits, `#FROUND 1`) with no divider: each division is a times 1/b, with 1/b by
Newton in 3 iterations. The counts of the pairs are constants of the program. The weights go out in two bursts, `out(0, WQA)` and
`out(0, WQB)`, one word a cycle, after `toma(2)`, which marks the start of the safe window in the long gap. The program of one channel
has 909 instructions and 997 words of data, 27 below the 1 024 of two M20K blocks: one more vector in the program doubles the memory.

**8 channels** (`gamma_canais8.v`): one sample a cycle at 320 MHz, one channel a cycle, one SAPHO for all. The mean has one memory of
8 × 64 words (`gamma_avrg_cl8.v`); the FIR is systolic (`gamma_fir8.v`): taps N − 1 cycles apart, one DSP block of the Agilex 5 per tap
(`tennm_mac` in `gamma_mac27.v`) with its chain adder, and the weights of the 8 channels in one MLAB per tap. The table of the orbit is in
M20K (`gamma_bcid8.v`). The statistics act only in the cycles of the chosen channel (`out(1)`), and `toma(3)` copies the weights to that
channel. The blocks go round the channels, one after the other.

**The two clocks** are unrelated: the samples (40 MHz with one channel, 320 MHz with 8) and SAPHO (55 MHz). The requests of SAPHO reach
the clock of the samples through two flip-flops; the data SAPHO sends change only before a request and are read after it, with no
synchronizer.

**What the code refuses**, so that a later change does not go wrong in silence: the synthesis stops if a sum passes 56 bits or the gap
has one stretch only per turn (`gamma_trechos.v`), if the 8 channels get N ≠ 8, weights ≠ 18 bits or d ≠ 20 bits (`gamma_fir8.v`,
`gamma_canais8.v`), or if the table of 8 channels gets N outside 2 to 8 (`gamma_bcid8.v`); the simulation stops if `E0` of
`gamma_bcid8` is not the word of BCID 0 of the table; the generator of the program stops if M − 1 > 25, where the counts of pairs of
the program would no longer match the pairs the circuit forms.

## What is here

| Path | What it holds |
|---|---|
| `rtl/` | the fixed modules: one channel `gamma_canal.v` (with `gamma_bcid.v`, `gamma_avrg_cl.v`, `gamma_linha.v`, `gamma_fir.v`), 8 channels `gamma_canais8.v` (with `gamma_bcid8.v`, `gamma_avrg_cl8.v`, `gamma_fir8.v`, `gamma_mac27.v`), and for both `gamma_trechos.v` and `gamma_fifo.v` |
| `sapho/` | the core of SAPHO, copied from the yanc at commit `eb039cc9` |
| `case/EMB_2.json` | the pulse: its constants (`k`), the scales of the weights (QA, QB), the widths of Sp and Qp, the window of the filter (`off`), and for each BCID of the orbit the filled bit and the class of the mean |
| `generated/` | written by `tools/build.sh`, never by hand: per configuration the C± program, the processor the yanc built from it and its memories, the top of the system (`gamma_sistema*.v`), the same top between registers for Quartus (`gamma_topo*.v`), the table of the orbit, the start of the mean and `gamma_par.json`. `one`: 1 channel, 100 turns per block. `eight`: 8 channels, 100 turns. `eight_sim`: 8 channels, 10 turns, for a shorter simulation |
| `tools/` | `gamma_programa.py` (the C± program), `gamma_hdl.py` (the top, the table and the start of the mean), `gamma_pesos.py` and `sapho_float.py` (the arithmetic of the weights and the floating point of SAPHO, bit for bit), `gamma_test.py` (the synthetic input, the generation, the check), `build.sh` |
| `sim/` | `run.sh`, the check; the testbenches of Verilator, `tb_gamma.cpp` (1 channel), `tb_gamma8.cpp` (8 channels), `tb_latency.cpp` and `tb_latency8.cpp` |
| `quartus/compile.sh` | the compilation in Quartus Pro, for resources and timing |

## The check

```sh
sh sim/run.sh
```

It makes a synthetic input (`tools/gamma_test.py seq`: pile-up on the filled BCs, the wave of `EMB_2`, Gaussian noise of 8.7 counts
and a pedestal of 1 000, 300 orbits repeated around), simulates the circuit in Verilator and rebuilds in the model, from the instants
the testbench wrote, what the circuit should have done: d of every sample, the sums of each block and the weights from them (with the
arithmetic of the program in the floating point of SAPHO), the two outputs of every sample with the weights in force, and the writing
of the weights inside the window with no filled BC. Everything must be equal, bit for bit, and there must be at least one exchange of
weights per channel. One channel runs the program of the hardware until two exchanges; 8 channels run `generated/eight_sim` until
every channel has had one copy. It needs Verilator, Python 3 and numpy; on Windows, with the Verilator of AURORA,
`VERILATOR="perl <msys>/mingw64/bin/verilator"` with `<msys>/mingw64/bin` on the `PATH`. CI runs it on every pull request.

On 2026-12-20 (Verilator 5.048, Windows) one channel ran 43.5 million samples, 2 201 requests and 2 exchanges, and 8 channels ran
162.7 million cycles, 8 copies; everything equal.

**The DSP block in simulation.** `gamma_mac27.v` instantiates the primitive of the Agilex 5. With `GAMMA_MAC_MODEL` defined it is a
behavioural model with the same registers and arithmetic, which is what `sim/run.sh` uses. On 2026-12-20 the 8-channel check above was
built both ways, with the model and with the simulation model of the primitive that comes with Quartus Pro 26.3
(`quartus/eda/fv_lib/verilog/tennm`, `tennm_atoms.sv` and `tennm_mac_encrypt.v`, whose `input tri0`/`input tri1` Verilator 5.050 needs
as `input wire`), on the same input: every output file was identical, 162.7 million cycles. The model of Quartus is not
redistributable, so it is not here.

**Latency.** `tb_latency.cpp` and `tb_latency8.cpp` put the amplitude weights in an impulse at tap J and an isolated sample of +50 ADC
at the input, and find when the output moves. One channel: J BCs after the sample, as the mean, the line and the FIR are combinational.
8 channels: J BCs plus 10 cycles of 320 MHz (31.25 ns: 5 cycles to d in `gamma_avrg_cl8`, 5 from d to the output in `gamma_fir8`),
the same for J = 0 to 3 and channels 0, 3 and 7. The registers of input and output of `gamma_topo*.v` are outside this count. To
build them (Verilator, from this folder):

```sh
verilator --cc --exe --build -O2 -Wno-fatal --top-module gamma_canal -GM=8 -GQA=15 -CFLAGS -DMTAPS=8 -CFLAGS -DQAMP=15 \
    -y rtl rtl/gamma_canal.v sim/tb_latency.cpp --Mdir build/lat1 -o Vlat        # then: build/lat1/Vlat <J> 200 50
verilator --cc --exe --build -O2 -Wno-fatal +define+GAMMA_MAC_MODEL --top-module gamma_canais8 -GM=8 -GQA=15 -CFLAGS -DMTAPS=8 \
    -CFLAGS -DQAMP=15 -y rtl rtl/gamma_canais8.v sim/tb_latency8.cpp --Mdir build/lat8 -o Vlat   # then: build/lat8/Vlat <J> <channel> 30 50
```

## Generating again

```sh
YANC=/path/to/yanc sh tools/build.sh
```

writes `generated/` again from `case/EMB_2.json`: the programs, the tops, the tables, and compiles each program with the yanc of
`YANC` (a clone with its compilers built, with no uncommitted change). With the yanc at `eb039cc9` it gives the files that are here.
Another pulse needs its own case file: the constants of the pulse come from the study that designed the filter, outside this
repository.

## Quartus

```sh
bash quartus/compile.sh one            # 1 channel: samples at 25 ns, SAPHO at 18.18 ns
bash quartus/compile.sh eight <seed>   # 8 channels: samples at 3.125 ns, SAPHO at 18.18 ns
```

Agilex 5 A5ED065BB32AE6SR0, Quartus Pro 26.3, every pin virtual but the two clocks. Table 1 has the result of 2026-12-20 for the
files of `generated/`. With 8 channels the slack depends on the placement: a change counts as better or worse only over seeds 1, 2 and
3. The worst path lies in the chain of the DSP blocks of the FIR or goes from the valid bit of the statistics to the word of the FIFO.

Table 1: resources and Fmax (slow model, 0 °C), Quartus Pro 26.3.

| | samples | SAPHO (55 MHz asked) | ALMs | registers | RAM blocks | DSP blocks |
|---|---|---|---|---|---|---|
| 1 channel (40 MHz asked) | 61.3 MHz | 62.2 MHz | 2 741 | 2 525 | 4 | 55 |
| 8 channels (320 MHz asked), seed 1 | 339.4 MHz | 61.6 MHz | 2 955 | 8 409 | 6 | 55 |
| 8 channels, seed 2 | 323.4 MHz | 60.7 MHz | 2 950 | 7 773 | 6 | 55 |
| 8 channels, seed 3 | 330.0 MHz | 62.3 MHz | 2 946 | 7 998 | 6 | 55 |

## What has not been done

The circuit has not run on a board: everything above is simulation and the reports of Quartus. On a board, `SEMENTE = 1` in the top
(`tools/gamma_hdl.py`) starts the mean from the samples of the first two orbits instead of the file of the simulation. The weights for
a new pulse need its constants in a case file.
