#!/bin/sh
# run.sh -- the check of the gamma online filter: the Verilog simulated in Verilator against the model, bit for bit, on a synthetic
# input (tools/gamma_test.py). One channel with the program of the hardware (100 turns of stretches per block) until two exchanges of
# weights; 8 channels with the program of generated/eight_sim (10 turns per block) until every channel has had a copy of its weights,
# the DSP blocks by their behavioural model (GAMMA_MAC_MODEL). It stops at the first difference.
#
#   sh sim/run.sh [one|eight]          both by default
#
# VERILATOR: the command of Verilator (default verilator; on Windows, with the Verilator of AURORA, "perl <msys>/mingw64/bin/verilator"
# and <msys>/mingw64/bin on the PATH). PYTHON: default python3, else python. Work files in build/ (ignored by git).
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
VERILATOR=${VERILATOR:-verilator}
if [ -z "$PYTHON" ]; then
    if command -v python3 >/dev/null 2>&1 && python3 -c 'import numpy' 2>/dev/null; then PYTHON=python3; else PYTHON=python; fi
fi
WHAT=${1:-all}
B="$HERE/build"
mkdir -p "$B"
cd "$HERE"
$PYTHON tools/gamma_test.py seq case/EMB_2.json "$B/seq.bin" 300 1

par() { $PYTHON -c "import json; p = json.load(open('$1/gamma_par.json')); print($2)"; }

if [ "$WHAT" = all ] || [ "$WHAT" = one ]; then
    G=generated/one
    $VERILATOR --cc --exe --build -j 4 -O3 --x-assign fast -CFLAGS -O2 --top-module gamma_sistema -Wno-fatal -y rtl -y sapho \
        $G/gamma_sistema.v $G/gamma_sapho.v "$HERE/sim/tb_gamma.cpp" --Mdir "$B/obj1" -o Vsim > "$B/build1.log" 2>&1 ||
        { tail -30 "$B/build1.log"; exit 1; }
    set -- $(par $G "p['M'], p['WD'], p['WYA'], p['WYB'], p['N_ORB']")
    # two exchanges: 2 blocks of N_ORB turns of 11 requests, each request about 5.5 orbits at these clocks, with room to spare
    (cd $G && "$B/obj1/Vsim" "$B/seq.bin" "$B/one" 18182 2 $(( 3 * $5 * 60 * 3564 + 4000000 )) $2 $3 $4 $(( 2 * $1 )))
    (cd $G && $PYTHON "$HERE/tools/gamma_test.py" confere . "$B/seq.bin" "$B/one")
    rm -f "$B/one.bin"
fi

if [ "$WHAT" = all ] || [ "$WHAT" = eight ]; then
    G=generated/eight_sim
    $VERILATOR --cc --exe --build -j 4 -O3 --x-assign fast -CFLAGS -O2 +define+GAMMA_MAC_MODEL --top-module gamma_sistema8 -Wno-fatal \
        -y rtl -y sapho $G/gamma_sistema8.v $G/gamma_sapho8.v "$HERE/sim/tb_gamma8.cpp" --Mdir "$B/obj8" -o Vsim > "$B/build8.log" 2>&1 ||
        { tail -30 "$B/build8.log"; exit 1; }
    set -- $(par $G "p['M'], p['WD'], p['WYA'], p['WYB'], p['LAT_D'], p['N_ORB']")
    # the path of the sequence relative to $G, where the simulation runs (a native Windows build does not read /c/... paths)
    sed "s#^\([^ ]*\) #../../build/seq.bin #" $G/canais.txt > "$B/canais8.txt"
    (cd $G && "$B/obj8/Vsim" "$B/canais8.txt" "$B/eight" 18182 1 100 $(( 8 * $6 * 11 * 16 * 3564 * 8 + 40000000 )) $2 $3 $4 $(( 2 * $1 )) $5)
    (cd $G && $PYTHON "$HERE/tools/gamma_test.py" confere8 . "$B/seq.bin" "$B/eight")
    rm -f "$B"/eight_c*.bin
fi
echo "run.sh: the circuit equals the model"
