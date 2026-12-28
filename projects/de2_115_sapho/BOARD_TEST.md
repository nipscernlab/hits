# Testing HITS with SAPHO on the DE2-115

This guide is for the student who has the DE2-115 board and for the AI assistant
(Claude or another) that helps them. It goes from a computer with nothing installed
to the finished test and the report. Follow the order and do not skip the checks:
each one says whether the step before it worked.

**This project has never run on a board.** Everything in it was checked in simulation
and by the Quartus compiler, not on hardware. You are the first. When something does
not match this guide, that is a result, not a mistake of yours: write down what you
saw, take a photo and report it (section 11), instead of working around it.

## 0. For the assistant that helps the student

- The facts about HITS, SAPHO, YANC and AURORA are in their repositories, not in
  general knowledge: none of them exists outside the NIPS-CERN group. Read the file
  before you answer. The main ones: this guide, the
  [README of this folder](README.md), `software/hits_menu.cpp` and the register
  map in [docs/guide/configuring.md](../../docs/guide/configuring.md).
- When you deduce something instead of reading it, say that you deduced it.
- Do not edit the generated files (`hits_menu.v`, the `.mif` files,
  `pc_hits_menu_mem.txt`, `sapho/`), the pins in `hits_de2_115.qsf` or
  `signaltap/stp1.stp`. If one of them looks wrong, report it.
- If a step fails, stop there and help the student describe what happened
  (section 11). Do not change the project to make the test pass.
- No password, token or key goes into a file, a commit or a report.

## 1. What you are going to test

```
          50 MHz crystal
               |
              PLL ------------------- 25 MHz ------------------+
               | 40 MHz                                        |
   +-----------+------------------+                +-----------+-----------+
   | SAPHO (processor, 16 bits)   | <-- link 0 --- | myKeyPS2   <- PS/2 keyboard
   | runs software/hits_menu.cpp  | --- link 1 --> | myVGAText  -> VGA monitor
   +-----------+------------------+                +-----------------------+
               | configuration bus (hits_sapho.v)
   +-----------+------------------+
   | hits: the simulator of the   | --> Signal Tap (waveforms over JTAG)
   | TileCal readout chain        | --> hex_debug -> 7-segment displays
   +------------------------------+
```

SAPHO is a soft-core processor whose hardware is generated for the program it runs.
The program, `software/hits_menu.cpp`, shows a menu on the monitor, reads numbers
from the keyboard and writes them to the registers of `hits`: the occupancy (how
often a hit happens), the pedestal (the baseline of the ADC), the mode, the size of
the orbit, and run or stop. The 7-segment displays show what reached `hits`, and
Signal Tap shows the waveforms that `hits` produces.

## 2. What you need

Hardware:

- the Terasic DE2-115, its 12 V supply and the USB cable (*USB Blaster* port);
- a VGA monitor that takes 640 x 480 at 60 Hz, and a VGA cable;
- a PS/2 keyboard. A USB keyboard on a passive PS/2 adapter only works if the
  keyboard itself still speaks PS/2, and many do not: use a real PS/2 keyboard if you
  can. The layout can be ABNT2 or US; the menu only uses the digits, `-`, Enter and
  Backspace, which are in the same place on both.

Software, on Windows 10 or 11:

| What | Version | For |
|---|---|---|
| Quartus Prime Lite, with the Cyclone IV support and Signal Tap | **24.1std.0** | programming the board, Signal Tap; compiling (path B) |
| The driver of the first-generation USB-Blaster | comes with Quartus, in `<quartus folder>\drivers\usb-blaster`; the installer may not install it (section 5, step 5) | programming the board |
| Git for Windows (brings Git Bash) | any recent one | everything |
| MSYS2, with `gcc`, `make`, `bison`, `flex` | any recent one | path B: compiling YANC |
| Node.js and the installation of AURORA | what `setup.bat` installs | path B: AURORA |

There are two paths in this guide:

- **Path A, the ready bitstream:** you download the project already compiled and test
  it. It is quick and enough for the test. Section 3, then sections 5 to 11.
- **Path B, from the sources:** you compile YANC, run AURORA from its sources with the
  newest YANC, generate the processor, simulate and compile everything yourself. Do it
  after path A, or when the group asks. Section 4, then sections 5 to 11.

## 3. Path A: the ready bitstream

1. Get the repository at the commit of the bitstream (in Git Bash; use a short path,
   with no spaces and outside OneDrive):

       mkdir -p /c/Dev && cd /c/Dev
       git clone https://github.com/nipscernlab/hits.git
       cd hits
       git checkout de2-115-bitstream-v2

   Git warns that you are in "detached HEAD": that is expected, you are at the exact
   commit the bitstream was compiled from. That commit is older than this guide, so
   the guide is not in that folder: keep it open on GitHub
   (`projects/de2_115_sapho/BOARD_TEST.md` on the `main` branch). The files of the
   project are the same.

2. Download the three files of the pre-release
   [de2-115-bitstream-v2](https://github.com/nipscernlab/hits/releases/tag/de2-115-bitstream-v2):
   `hits_de2_115.sof`, `stp1.stp` and `SHA256SUMS`.

3. Check that the download is complete. In PowerShell, in the download folder:

       Get-FileHash hits_de2_115.sof

   The hash must be the one `SHA256SUMS` lists for it (it starts with `B04B0296`). If
   it is different, download the file again.

4. Put the `.sof` where the project expects it:
   `C:\Dev\hits\projects\de2_115_sapho\output_files\hits_de2_115.sof` (create the
   folder `output_files` if it does not exist). The `stp1.stp` of the release is the
   same file as `projects\de2_115_sapho\signaltap\stp1.stp` of the repository at that
   commit, so you do not need to copy it.

Go to section 5.

## 4. Path B: from the sources

### 4.1 The folders

YANC and AURORA must be side by side in the same folder, because the script that gives
the newest YANC to AURORA looks for `..\Aurora` next to `yanc`. Use a short local path,
never OneDrive, Dropbox or a network drive (AURORA refuses them):

```
C:\Dev\
   hits\     the simulator and this project
   yanc\     the compiler of SAPHO
   aurora\   the IDE of SAPHO
```

In Git Bash:

    mkdir -p /c/Dev && cd /c/Dev
    git clone https://github.com/nipscernlab/hits.git
    git clone https://github.com/nipscernlab/yanc.git
    git clone https://github.com/nipscernlab/aurora.git

### 4.2 Compiling YANC

YANC is compiled with MSYS2. Install it from <https://www.msys2.org/>, open the
*MSYS2 MINGW64* terminal and install the tools:

    pacman -S mingw-w64-x86_64-gcc make bison flex

Then compile, in the same terminal:

    cd /c/Dev/yanc
    make

`make` leaves the compilers in `yanc/bin/` (`cppcomp.exe`, `asmcomp.exe` and the
others). The details are in `yanc/docs/develop/building.md`. After every `git pull` of
YANC, run `make` again: the compilers must come from the same commit as the rest of
YANC.

### 4.3 AURORA from its sources, with the newest YANC

AURORA normally downloads a released YANC (the version is fixed, and the release does
not have the fix of the keyboard and the screen of 2026-10-30 yet, yanc#64). To make it
use the YANC you have just cloned:

1. Install AURORA from its sources, in PowerShell:

       cd C:\Dev\aurora
       .\setup.bat

   It installs Git, Node.js and the dependencies, downloads the tools (Icarus Verilog,
   GTKWave and the released YANC) and offers to open AURORA. Let it finish and close
   AURORA. The details are in the README of `aurora`, "Building from source".

2. Give the newest YANC to AURORA. In a Windows command prompt (`cmd`), with MSYS2 in
   the `PATH` (change `C:\msys64` if MSYS2 is somewhere else):

       set PATH=C:\msys64\mingw64\bin;C:\msys64\usr\bin;%PATH%
       cd C:\Dev\aurora
       ..\yanc\Scripts\aurora.bat

   The script compiles YANC with the same recipe as a release and replaces together the
   folders `components\bin`, `SAPHO`, `Macros` and `Header` of AURORA. Nothing it writes
   is tracked by git. To go back to the released YANC one day:
   `node components/Scripts/download-yanc.cts --force` in `C:\Dev\aurora`.

3. Open AURORA from its sources: `npm start` in `C:\Dev\aurora`. The next `npm start`
   keeps the YANC of step 2.

### 4.4 The program

The program is `projects/de2_115_sapho/software/hits_menu.cpp`, in C++. SAPHO runs it
directly; there is no operating system. Read all of it: it is short. The parts that
matter:

```cpp
#pragma yanc nuioou 9          // 9 output ports: port p is register p of hits
#pragma yanc nuioin 3          // 3 input ports: ID, CAPS, STATUS
#pragma yanc nubits 16         // a 16-bit processor, the width of the bus
#define YANC_LINK_SYNC 0       // keyboard and screen on another clock (25 MHz)
#include <iostream>
```

- `out(p, x)` writes register `p` of `hits`; `in(p)` reads it. Only `ID` (0), `CAPS`
  (1) and `STATUS` (2) can be read, so the program keeps a copy of each value it wrote,
  and `write_all()` writes all of them when it starts.
- `cout <<` writes on the VGA screen and `cin >>` reads a line from the keyboard, with
  echo and Backspace.
- `show()` draws the menu; `main()` repeats: shows, reads an option, asks for the value
  with `read_int` or `read_uint`, writes.
- The size of the orbit (register 6) can only be written with the simulation stopped,
  so option 4 stops, writes and runs again.

### 4.5 Generating the processor (the `.v` of SAPHO)

YANC turns the program into the Verilog of a processor made for it. In Git Bash:

    cd /c/Dev/hits/projects/de2_115_sapho
    YANC=/c/Dev/yanc sh software/build.sh

It prints `stack depths from the program: SDEPTH 8, NDSTAC 8` and
`built: hits_menu.v, its memories and sapho/, with yanc <commit>`, and writes:

| File | What |
|---|---|
| `hits_menu.v` | the processor, the top module `hits_menu` |
| `hits_menu_inst.mif`, `hits_menu_data.mif` | the instruction and data memories |
| `pc_hits_menu_mem.txt` | the map from instruction to source line, for the simulation |
| `sapho/*.v` | the blocks of SAPHO, copied from YANC (processor core, ALU, keyboard, screen) |
| `hits_menu.yanc` | the commit of YANC that generated everything |

Then run `git status`. If you did not change the program and your YANC is at the commit
that `hits_menu.yanc` names, nothing changes: the files in the repository are exactly
what YANC generates. If your YANC is newer, `hits_menu.yanc` and maybe `sapho/` change:
write it down for the report.

`build.sh` refuses a YANC with uncommitted changes, and stops when YANC did not size
the stacks from the program.

**In AURORA (optional, to look at it):** the same program can be opened in AURORA.
Create a project (*Novo Projeto*), open the *Hub de Processadores*, create a processor
called `hits_menu` with the C++ language, replace its source by the contents of
`hits_menu.cpp` and compile. The TCMM terminal shows the compilation of the C++, TASM
the generation of the Verilog, and the output folder of the processor,
`hits_menu/hits_menu/`, receives `hits_menu.v` and the memories. The manual of AURORA
(chapters 4, 6 and 12) has the details. The files the board uses are the ones
`build.sh` writes; AURORA is for reading, compiling and simulating the program alone.
Nobody checked whether the `hits_menu.v` of AURORA is identical to the one in the
repository.

### 4.6 Simulating the whole system

The simulation runs the processor, `hits`, the keyboard, the screen and the displays
together, with a simulated keyboard that types the options. It needs Icarus Verilog in
the `PATH` (AURORA brings one in
`C:\Dev\aurora\components\Packages\msys\mingw64\bin`). In Git Bash:

    cd /c/Dev/hits/projects/de2_115_sapho
    sh sim/run.sh +screen

It takes about a minute and must end with `hits_menu: ok`. `+screen` prints the screen
at the end; it is the screen you will see on the monitor (section 6).

### 4.7 Compiling in Quartus

Open `C:\Dev\hits\projects\de2_115_sapho\hits_de2_115.qpf` in Quartus 24.1 and run
*Processing > Start Compilation*, or in a terminal in that folder:

    quartus_sh --flow compile hits_de2_115

It takes a few minutes. Check in the *Compilation Report*: no errors, no critical
warnings, and in the *Timing Analyzer* every slack positive. *Fitter > Summary* must
give about 7656 logic elements (7%). The bitstream is
`output_files\hits_de2_115.sof`.

## 5. Preparing the board

1. With the board off: the VGA cable to the monitor, the PS/2 keyboard to the PS/2
   port, the USB cable to the *USB Blaster* port and to the computer, the 12 V supply.
2. Switch SW19 (RUN/PROG) on **RUN** (manual of the DE2-115, section 4.1).
3. All the slide switches, SW0 to SW17, down.
4. Turn the board on with the power button. The factory demonstration of the board may
   start: that is fine, the next step replaces it.
5. Program the FPGA: in Quartus, *Tools > Programmer*. *Hardware Setup* =
   *USB-Blaster*, *Mode* = *JTAG*, *Add File* = the `.sof` of section 3 or 4.7, tick
   *Program/Configure*, *Start*. The bar must reach 100% (Successful). If *Hardware
   Setup* does not show the USB-Blaster, install the driver from
   `<quartus folder>\drivers\usb-blaster` with the Windows Device Manager. The DE2-115
   has the first-generation USB-Blaster, and the driver option of the Quartus installer
   may cover only the USB-Blaster II: in that case the Device Manager shows an unknown
   device (or *USB-Blaster* with a warning) when the board is on. Right-click it,
   *Update driver*, *Browse my computer for drivers*, point to the folder above and
   confirm. Then close and open *Hardware Setup*.

Programming over JTAG does not survive turning the board off: after that, program it
again.

## 6. What must appear

**The LEDs (green, LEDG0 to LEDG3):** LEDG0 blinks about once per second (the 40 MHz
clock is running), LEDG1 stays on (the PLL locked), LEDG3 stays off (no reset). LEDG2
may blink or stay on or off: it only keeps a signal from being optimized away.

**The monitor:** a black screen with white text. After a moment (the screen is cleared
first), exactly this:

```
HITS on SAPHO  ID 4854  CAPS 1000  running
 1 occupancy  65530 / 65536
 2 pedestal   146 ADC
 3 mode       2 (bit 0: a hit on every crossing, bit 1: the mask)
 4 orbit      3564 crossings
 7 run / stop
option?
```

with an underline cursor blinking after `option?`. Options 5 and 6 are missing on
purpose: they only exist in a build with jitter, and `CAPS 1000` says that this build
does not have it.

**The displays (HEX7 to HEX0):** with all the switches down, `0` on HEX7 and dashes
from HEX4 to HEX0 (the value 0 on the switches is not a register: see section 8).

If any of this is different, stop and report it (section 11).

## 7. Using the menu

Type the number of an option and press Enter; then type the value and press Enter. What
you type appears on the screen, and Backspace deletes. After each change the menu is
drawn again with the new value.

| Option | Asks for | Range | What it does in `hits` |
|---|---|---|---|
| 1 occupancy | the probability of a hit, in 1/65536 | 0 to 65535 | per filled crossing |
| 2 pedestal | the baseline of the ADC, in counts | -4096 to 4095 | shifts every sample |
| 3 mode | bit 0: a hit on every crossing (no draw); bit 1: the bunch-train mask | 0 to 3 | |
| 4 orbit | crossings per orbit | 1 to 3564 | stops, writes, runs again |
| 7 run / stop | nothing | | toggles RUN; stopped, `hits` stays in reset |

A value out of range gives `out of range` and asks again. A letter where a value goes
counts as out of range; a letter where an option goes gives `options 1 to 7`. Two known
limits of the 16-bit word: a number above 65535 wraps around (70000 becomes 4464), and
so does a negative number for the occupancy (-5 becomes 65531).

KEY0 (button KEY[0]) restarts everything: the menu comes back with the values of
section 6.

## 8. The displays

The registers of `hits` cannot be read back, so the displays show the last value that
reached `hits` in each one, in decimal, read on the bus itself.

| SW17 | SW3 to SW0 (binary) | HEX7 | HEX5 | HEX4 to HEX0 |
|---|---|---|---|---|
| down | 2 to 8 | the number of the register | `-` if negative | the value |
| down | any other | the number | | dashes |
| up | any | the hits per second, on the eight digits, updated every second | | |

SW3 to SW0 is binary: 2 = SW1 up; 3 = SW1 and SW0; 4 = SW2; 5 = SW2 and SW0;
6 = SW2 and SW1; 7 = SW2, SW1 and SW0; 8 = SW3. The registers: 2 RUN (1 running,
0 stopped), 3 occupancy, 4 pedestal, 5 mode, 6 orbit, 7 phase0, 8 sigma.

## 9. The test

Write down what you see at each step, with a photo of the screen and of the displays
where the step asks for one.

The expected hit rates come from the bunch-train mask: 2340 filled crossings in the
3564 of an orbit (2016 in the first 3000). One second has 11 223 orbits and a third, so
the rate changes by up to about a thousand from one second to the next, and by a few
thousand when there is a draw.

| Mode | Occupancy | Orbit | Hits per second |
|---|---|---|---|
| 2 (mask) | 65530 | 3564 | about 26 260 000 |
| 2 (mask) | 20000 | 3564 | about 8 015 000 |
| 1 (every crossing, no mask) | any | any | exactly 40 000 000 |
| 3 (every filled crossing) | any | 3564 | about 26 263 000 |
| 0 (draw, no mask) | 20000 | any | about 12 207 000 |
| 2 (mask) | 655 | 3000 | about 269 000 |
| stopped, or occupancy 0 | | | 0 |

1. **Start.** Program the board (section 5). Check the LEDs and the screen of
   section 6. *Photo of the screen.*
2. **The registers.** SW17 down. SW3 to SW0 = 3, 4, 5, 6 and 2, one at a time: the
   displays show `3  65530`, `4    146`, `5      2`, `6   3564`, `2      1`. *Photo of
   one of them.*
3. **The rate.** SW17 up: about 26 260 000. *Photo.*
4. **Occupancy.** Option 1, value 20000. The menu shows
   `1 occupancy  20000 / 65536`. SW17 down with SW = 3: `3  20000`. SW17 up: about
   8 015 000.
5. **Mode.** Option 3 with 1: exactly 40 000 000. Then option 3 with 3: about
   26 263 000. Then option 3 with 0: about 12 207 000. Then option 3 with 2 again.
6. **Negative pedestal.** Option 2, value -5. The menu shows
   `2 pedestal   -5 ADC`; SW17 down, SW = 4: `4 -    5`.
7. **Out of range.** Option 4, value 9999: `out of range`, and it asks again; SW = 6
   still shows 3564. Then 3000: the menu shows `4 orbit      3000 crossings`, SW = 6
   shows `6   3000`, and the screen still says `running`.
8. **Stop and run.** Option 7: `stopped` on the first line, SW = 2 shows `2      0`,
   SW17 up shows 0. Option 7 again: `running`, SW = 2 shows 1.
9. **Signal Tap.** Option 2 with 146 and option 1 with 655, then section 10. With SW17
   up, about 269 000.
10. **The pedestal in the waveform.** Option 2 with 500 and capture again (section 10):
    the whole curve of the ADC goes up by 354.
11. **Reset.** Press KEY0: the screen clears and shows the menu of section 6 again, and
    SW = 3, 4, 6 show 65530, 146, 3564.

## 10. Signal Tap: the waveforms

Signal Tap is a logic analyzer inside the FPGA: it records signals of the project while
it runs and sends them to Quartus over the same USB cable. This project records the
outputs of `hits` on the 40 MHz clock, 8192 samples (about 200 us, more than two
orbits), starting a little before the first hit after you tell it to run.

| Signal | What it is | Shown as |
|---|---|---|
| `hits_out` | 1 on a crossing with a hit (the trigger) | a wire |
| `bt_mask_out` | 1 on a filled crossing of the bunch-train mask | a wire |
| `energy_out[12..0]` | the energy drawn for the hit | line chart, unsigned |
| `shaper_clip[11..0]` | **the ADC samples**: pedestal + pulse + noise, from 0 to 4095 | line chart, unsigned |
| `noise_out[16..0]` | the noise added | line chart, signed |
| `shaper_out[29..0]` | the shaped pulse before the ADC | line chart, signed |

1. With the board programmed (section 5) and the project open in Quartus
   (`hits_de2_115.qpf` in `C:\Dev\hits\projects\de2_115_sapho`), *Tools > Signal Tap
   Logic Analyzer*. It opens the `signaltap/stp1.stp` of the project.
2. In the *JTAG Chain Configuration* panel (top right): *Hardware* = *USB-Blaster*,
   *Device* = the EP4CE115. In the *SOF Manager*, button `...`: choose the `.sof` you
   programmed. The status must say that the instance is ready, not that the project is
   different. Do **not** program again from here, unless the status asks for it.
3. *Processing > Run Analysis* (the single capture, not *Autorun*). As the menu is
   running, a hit comes at once and the capture fills: the status goes from *Waiting for
   trigger* to *Acquiring* and ends in a fraction of a second.
4. The *Data* tab shows the waveforms. Click on the wave area to zoom in and use the
   right button to zoom out; to see the 8192 samples, zoom out until they fit. If a bus
   appears as numbers instead of a curve, right-click its name, *Bus Display Format*,
   *Unsigned Line Chart* (or *Signed Line Chart* for `noise_out` and `shaper_out`).
5. What to look for with pedestal 146 and occupancy 655:
   - `shaper_clip` stays near 146 with a small noise (a few counts) and, after each hit,
     a pulse that rises and returns to the pedestal;
   - `hits_out` only pulses where `bt_mask_out` is 1 (the gaps of the mask have no
     hits);
   - `energy_out` changes at each hit.
   *Screenshot of the whole acquisition and of one pulse zoomed in.*
6. Save the capture: *File > Export*, format `.csv`, with the name
   `capture_ped146_occ655.csv`. For step 10 of section 9, the same with
   `capture_ped500_occ655.csv`.

If the status says that the project does not match, the `.sof` of the *SOF Manager* is
not the one that was programmed, or the repository is not at the commit of the `.sof`
(section 3, step 1).

## 11. The report

Send it to whoever asked for the test and post it on issue
[#14](https://github.com/nipscernlab/hits/issues/14) of `hits`:

1. the path (A or B), the commit (`git log -1 --oneline` in `C:\Dev\hits`), the version
   of Quartus and, on path B, the commit of YANC (`hits_menu.yanc`) and the output of
   `git status` after `build.sh`;
2. for each step of section 9: what you saw and whether it matched; the photos the steps
   ask for;
3. the screenshots and the two `.csv` files of section 10;
4. everything that did not match, with what you did just before.

## 12. When something goes wrong

- **The monitor says "no signal" or "out of range":** check the VGA cable and whether the
  monitor takes 640 x 480 at 60 Hz. LEDG0 must be blinking; if it is not, the FPGA is not
  programmed (section 5).
- **The screen shows the menu, but typing does nothing:** the keyboard may not speak PS/2
  (a USB keyboard on an adapter); try another one. Unplugging and plugging a PS/2 keyboard
  with the board on can confuse it: plug it in and press KEY0.
- **Wrong characters on the screen, or a key repeated or lost:** that is exactly what the
  fix yanc#64 is about. Report it with a photo and with the commit of YANC in
  `hits_menu.yanc`.
- **The displays show dashes:** SW3 to SW0 is not between 2 and 8 (section 8).
- **The rate is 0:** the simulation is stopped (`stopped` on the screen, option 7), or the
  occupancy is 0.
- **Programmer: "No hardware":** the driver of the USB Blaster (section 5, step 5), or the
  cable on the wrong USB port of the board (it must be the one marked *USB Blaster*).
- **The Altera or Intel site answers 403 (Forbidden) when you download Quartus:** a VPN or
  a tunnel may be in the way. With Cloudflare WARP (used, for example, to reach the
  computer remotely), take the Altera and Intel domains out of the tunnel in the exclusion
  settings of WARP, or turn WARP off during the download.
- **`build.sh` says "no compilers":** run `make` in the folder of YANC (section 4.2).
- **`build.sh` says that YANC "has uncommitted changes":** something changed in your clone
  of YANC; run `git status` there. Do not commit or reset anything in it without asking the
  group.
- **`sim/run.sh` says `iverilog: command not found`:** put Icarus in the `PATH`
  (section 4.6).
