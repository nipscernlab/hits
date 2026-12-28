"""Cycle-by-cycle integer model of pzc_ped_track.v (the PZC of the board with the ARM), and its check against the
testbench of the regression build `pzc`.

    iverilog -DPZC_TB_TEXT -o pzc.vvp testbenches/pzc_tb.v \
        ../projects/de10_nano_arm/hardware/reconstruction/pzc/pzc_ped_track.v
    vvp pzc.vvp                 # writes pzc_tb.txt: bt_mask in io_out pedestal, one line per cycle
    python pzc_model.py pzc_tb.txt

For the build `pzc_31_gaps`, add -DTB_31_GAPS to iverilog and the scheme to the model:

    python pzc_model.py pzc_tb.txt hllhc

It prints whether io_out and pedestal are equal to the model on every cycle, and the baseline that the PZC leaves:
the mean of io_out/(M+1) in the long gaps, per orbit, and how far the pedestal register is from the input pedestal.
The model follows the non-blocking semantics: every register takes its new value from the values of the cycle before.
"""
import sys

M, K_CORR, F, G = 1935, 16, 4, 2
# the wait of the accumulator correction by COLLISION_TYPE, as in pzc_ped_track.v
BT_NUM = {"2017": 16, "mc23": 16, "2448b": 16, "2748b": 16, "hllhc": 8, "8b4e": 8}
ORBIT = 3564


def rshift(v, n):
    return v >> n                        # Python >> is floor, as Verilog >>> on signed values


def model(rows, collision_type="2017"):
    bt_num = BT_NUM[collision_type]
    SH = M.bit_length() + G               # $clog2(M+1) + PED_GAIN_SHIFT: 13 with M = 1935
    ped_q = out_delay = m_out = s = cont1 = cont_bt = 0
    out = []
    for mask, x_in in rows:
        x_q = (x_in << F) - ped_q
        io_q = x_q + out_delay + M * x_q
        out.append((rshift(io_q + (1 << (F - 1)), F), rshift(ped_q + (1 << (F - 1)), F), ped_q))
        n_out_delay = x_q + out_delay - m_out
        n_cont_bt = cont_bt + 1 if mask == 0 else 0
        n_ped, n_m, n_s, n_c = ped_q, m_out, s, cont1
        if cont_bt >= bt_num:
            if cont1 == K_CORR:
                m_new = rshift(s, 4)
                n_m = m_new
                n_ped = ped_q + rshift(m_new + (1 << (SH - 1)), SH)
                n_c, n_s = 0, 0
            else:
                n_m, n_c, n_s = 0, cont1 + 1, s + io_q
        else:
            n_c, n_s, n_m = 0, 0, 0
        ped_q, out_delay, m_out, s, cont1, cont_bt = n_ped, n_out_delay, n_m, n_s, n_c, n_cont_bt
    return out


def main(path, collision_type="2017"):
    rows, sim = [], []
    for line in open(path):
        b, i, io, p = (int(v) for v in line.split())
        rows.append((b, i))
        sim.append((io, p))
    mod = model(rows, collision_type)
    bad = [k for k, (a, b) in enumerate(zip(sim, mod)) if a != b[:2]]
    print(f"{len(rows)} cycles: " + ("io_out and pedestal equal to the model on every cycle" if not bad
                                    else f"{len(bad)} cycles differ, the first at {bad[0]}: sim {sim[bad[0]]}, model {mod[bad[0]][:2]}"))
    # baseline in the long gaps of each orbit (the testbench pedestal is 100, then 125 from the middle of the run)
    n = len(rows)
    for o in range(n // ORBIT):
        g = [k for k in range(o * ORBIT, (o + 1) * ORBIT) if rows[k][0] == 0 and k % ORBIT >= 3443 + 32]
        base = sum(sim[k][0] for k in g) / len(g) / (M + 1)
        ped = 100 + (25 if o * ORBIT >= n // 2 else 0)
        pq = [mod[k][2] / 2 ** F for k in g]
        print(f"orbit {o}: baseline in the end gap {base:+.3f} ADC, pedestal register {min(pq):.2f} to {max(pq):.2f} "
              f"(input pedestal {ped})")
    return 0 if not bad else 1


if __name__ == "__main__":
    sys.exit(main(*(sys.argv[1:] or ["pzc_tb.txt"])))
