#!/bin/bash
# compile.sh -- compiles the gamma online filter in Quartus Pro for the Agilex 5, only to measure resources and timing: the system
# (the circuit and its SAPHO) between registers (gamma_topo*.v), every pin virtual but the two clocks, which are unrelated.
#
#   bash quartus/compile.sh one   [seed]      one channel, samples at 40 MHz (25 ns), SAPHO at 55 MHz (18.18 ns)
#   bash quartus/compile.sh eight [seed]      8 channels, samples at 320 MHz (3.125 ns), SAPHO at 55 MHz
#
# It reads rtl/, sapho/ and generated/<one|eight>/ and writes quartus/build_<one|eight>_s<seed>/: the project, compile.log, fmax.txt
# (Fmax of each clock, slow model), resources.txt (the summary and the use by entity) and, for 8 channels, paths.txt (the 30 worst paths
# of the clock of the samples). The slack at 320 MHz depends on the placement: an 8-channel change counts only over seeds 1, 2 and 3.
# QUARTUS_PRO: the bin/ folder of Quartus Pro (default ~/altera/26.3pro/quartus/bin). Periods: T_SAMPLES and T_SAPHO, in ns.
set -e
WHICH=${1:?one or eight}
SEED=${2:-1}
HERE="$(cd "$(dirname "$0")/.." && pwd)"
Q=${QUARTUS_PRO:-$HOME/altera/26.3pro/quartus/bin}
case "$WHICH" in
    one)   TOP=gamma_topo;  G=$HERE/generated/one;   T1=${T_SAMPLES:-25}
           FILES="gamma_topo.v gamma_sistema.v gamma_sapho.v"
           RTL="gamma_bcid gamma_avrg_cl gamma_linha gamma_fir gamma_trechos gamma_fifo gamma_canal" ;;
    eight) TOP=gamma_topo8; G=$HERE/generated/eight; T1=${T_SAMPLES:-3.125}
           FILES="gamma_topo8.v gamma_sistema8.v gamma_sapho8.v"
           RTL="gamma_bcid8 gamma_avrg_cl8 gamma_fir8 gamma_mac27 gamma_trechos gamma_fifo gamma_canais8" ;;
    *) echo "compile.sh: one or eight" >&2; exit 1 ;;
esac
T2=${T_SAPHO:-18.18}
B=$HERE/quartus/build_${WHICH}_s$SEED
rm -rf "$B"
mkdir -p "$B"
cp "$G"/* "$B"/
cd "$B"
{
    echo 'set_global_assignment -name FAMILY "Agilex 5"'
    echo 'set_global_assignment -name DEVICE A5ED065BB32AE6SR0'
    echo "set_global_assignment -name TOP_LEVEL_ENTITY $TOP"
    echo "set_global_assignment -name SEED $SEED"
    for f in $FILES; do echo "set_global_assignment -name VERILOG_FILE $f"; done
    for f in $RTL; do echo "set_global_assignment -name VERILOG_FILE $HERE/rtl/$f.v"; done
    for f in processor core ula instr_dec addr_dec; do echo "set_global_assignment -name VERILOG_FILE $HERE/sapho/$f.v"; done
    echo "set_global_assignment -name SDC_FILE $TOP.sdc"
    echo 'set_instance_assignment -name VIRTUAL_PIN ON -to *'
    echo 'set_instance_assignment -name VIRTUAL_PIN OFF -to clk'
    echo 'set_instance_assignment -name VIRTUAL_PIN OFF -to clks'
} > $TOP.qsf
{
    echo "create_clock -period $T1 -name clk [get_ports clk]"
    echo "create_clock -period $T2 -name clks [get_ports clks]"
    echo 'set_clock_groups -asynchronous -group [get_clocks clk] -group [get_clocks clks]'
} > $TOP.sdc
echo "PROJECT_REVISION = \"$TOP\"" > $TOP.qpf
"$Q/quartus_sh" --flow compile $TOP > compile.log 2>&1 || { tail -30 compile.log; exit 1; }
STA=$(find . -name "$TOP.sta.rpt" | head -1)
FIT=$(find . -name "$TOP.fit.rpt" | head -1)
grep -A8 '; Fmax Summary' "$STA" | grep MHz > fmax.txt
grep -i 'ALMs\|dedicated logic registers\|block memory bits\|RAM Blocks\|DSP Blocks' "$(find . -name "$TOP.fit.summary" | head -1)" > resources.txt
awk '/Fitter Resource Utilization by Entity/,/^\+-+\+$/' "$FIT" | head -200 >> resources.txt
if [ "$WHICH" = eight ]; then
    cat > paths.tcl <<T
project_open $TOP
create_timing_netlist -model slow
read_sdc
update_timing_netlist
report_timing -setup -to_clock clk -npaths 30 -detail summary -panel_name paths -file paths.txt
T
    "$Q/quartus_sta" -t paths.tcl > paths.log 2>&1
fi
cat fmax.txt
head -6 resources.txt
