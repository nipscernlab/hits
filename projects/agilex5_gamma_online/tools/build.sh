#!/bin/sh
# build.sh -- writes generated/ again: for the pulse of case/EMB_2.json, the C± program of SAPHO, the top of the system, the table of
# the orbit and the start of the mean per class (tools/gamma_test.py gera), and compiles each program with YANC.
#
#   YANC=/path/to/yanc sh tools/build.sh
#
#   generated/one        1 channel, 100 turns of stretches per block: the hardware (quartus/compile.sh one) and sim/run.sh
#   generated/eight      8 channels, 100 turns per block: the hardware (quartus/compile.sh eight)
#   generated/eight_sim  8 channels, 10 turns per block: sim/run.sh (the same circuit, a shorter simulation)
#
# YANC is a clone of github.com/nipscernlab/yanc with its compilers built (make), default c:/nipscern/yanc; the files in generated/ were
# compiled with commit eb039cc9 (generated/*/gamma_sapho.yanc). It refuses a clone with uncommitted changes. The start of the mean
# comes from the synthetic sequence of sim/run.sh (300 orbits, seed 1); a version of numpy that draws other numbers gives another start,
# which changes nothing in the check (the model starts from the same file). Never edit the files of generated/ by hand.
set -e
YANC=${YANC:-c:/nipscern/yanc}
HERE="$(cd "$(dirname "$0")/.." && pwd)"
BIN=
for d in "$YANC/bin" "$YANC/stage/bin" "$YANC/.smoke/bin"; do
    if [ -x "$d/yanc.exe" ] || [ -x "$d/yanc" ]; then BIN="$d"; break; fi
done
[ -n "$BIN" ] || { echo "build.sh: no compilers in $YANC (bin, stage/bin or .smoke/bin); run make there first" >&2; exit 1; }
Y="$BIN/yanc"; [ -x "$Y.exe" ] && Y="$Y.exe"
if [ -n "$(git -C "$YANC" status --porcelain --untracked-files=no)" ]; then
    echo "build.sh: $YANC has uncommitted changes; commit or clean them first" >&2
    exit 1
fi
if [ -z "$PYTHON" ]; then
    if command -v python3 >/dev/null 2>&1 && python3 -c 'import numpy' 2>/dev/null; then PYTHON=python3; else PYTHON=python; fi
fi
cd "$HERE"
mkdir -p build
$PYTHON tools/gamma_test.py seq case/EMB_2.json build/seq.bin 300 1
VER="yanc $(git -C "$YANC" log -1 --format='%h %cs')"
for spec in "one 1 100" "eight 8 100" "eight_sim 8 10"; do
    set -- $spec
    D=generated/$1
    rm -rf "$D"
    $PYTHON tools/gamma_test.py gera case/EMB_2.json build/seq.bin "$D" $2 $3
    N=gamma_sapho; [ "$2" = 8 ] && N=gamma_sapho8
    (cd "$D" && "$Y" $N.cmm > build.log 2>&1) || { cat "$D/build.log"; exit 1; }
    # keep the program, the processor, its memories and the table of lines; the rest is the log of the compilers
    (cd "$D" && rm -f build.log app_log.txt prog_log.txt src_lines.txt trad_opcode.txt ${N}_tb.v $N.asm)
    echo "$VER" > "$D/gamma_sapho.yanc"
    echo "build.sh: $D with $VER"
done
