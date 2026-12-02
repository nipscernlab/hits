"""The 64-phase tables of the LAr shaper (shaper_lar.v), one per region, from the measured waves in waves/.

For each region: the wave (t in ns, amplitude with the peak at 1) is sampled at
    t_k(phi) = t_peak + (k - P)*25 ns - phi,   k = 0..31,   phi = (j - 32)*25/64 ns,   j = 0..63,
by linear interpolation; outside the measured wave the pulse is 0. P = 2 in every region: phase 32 puts tap 2
on the peak (the pulse rises in about 50 ns), and what a phase loses before tap 0 is reported. Each tap is
round(h * 2**FB) in WC-bit two's complement; a line of the .mif is the 32 taps, tap 0 in the low bits, in
binary ($readmemb), one line per phase j.

It writes shaper_lar_<region>.mif here and summary.csv: the lost head, the last point of the measured wave (the tail it cuts), the
undershoot, and the error of the table (linear interpolation against a cubic one of the same wave, and the
rounding of the taps).
Usage: python make_lar.py            (from any folder)
"""
import csv
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REGIONS = ["EMB_PS", "EMB_1", "EMB_2", "EMB_3", "EMEC_PS", "EMEC_1", "EMEC_2", "EMEC_3",
           "HEC_0", "HEC_1", "HEC_2", "HEC_3", "FCal_1", "FCal_2", "FCal_3"]
NT, WC, FB = 32, 18, 16
TS = 25.0
P = 2


def load(region):
    t, a = np.loadtxt(os.path.join(HERE, "waves", f"{region}.csv"), delimiter=",", skiprows=1, unpack=True)
    return t, a


def sample(t, a, tt, kind="linear"):
    if kind == "linear":
        y = np.interp(tt, t, a)
    else:  # cubic through the 4 nearest points (Catmull-Rom on a uniform grid)
        dt = t[1] - t[0]
        u = (tt - t[0]) / dt
        i = np.clip(np.floor(u).astype(int), 1, len(t) - 3)
        f = u - i
        p0, p1, p2, p3 = a[i - 1], a[i], a[i + 1], a[i + 2]
        y = p1 + 0.5 * f * (p2 - p0 + f * (2 * p0 - 5 * p1 + 4 * p2 - p3 + f * (3 * (p1 - p2) + p3 - p0)))
    return np.where((tt >= t[0]) & (tt <= t[-1]), y, 0.0)


def table(t, a, P, kind="linear"):
    tp = t[np.argmax(a)]
    phi = (np.arange(64) - 32) * TS / 64
    k = np.arange(NT)
    tt = tp + (k[None, :] - P) * TS - phi[:, None]
    return sample(t, a, tt, kind), tp, phi


def main():
    rows = []
    for r in REGIONS:
        t, a = load(r)
        tp = t[np.argmax(a)]
        phi = (np.arange(64) - 32) * TS / 64
        # what a phase loses before tap 0: the wave at the times of taps -1, -2, ...
        lost = max(np.max(np.abs(sample(t, a, tp + (-m - P) * TS - phi))) for m in range(1, 40))
        h, tp, phi = table(t, a, P)
        hc, _, _ = table(t, a, P, "cubic")
        q = np.round(h * 2 ** FB).astype(np.int64)
        assert q.max() < 2 ** (WC - 1) and q.min() >= -2 ** (WC - 1), r
        tail = abs(a[-1])
        with open(os.path.join(HERE, f"shaper_lar_{r}.mif"), "w", newline="\n") as o:
            for j in range(64):
                o.write("".join(format(int(v) & (2 ** WC - 1), f"0{WC}b") for v in q[j][::-1]) + "\n")
        rows.append({"region": r, "t_peak_ns": round(float(tp), 3), "dt_ns": round(float(t[1] - t[0]), 4),
                     "lost_head": f"{lost:.2e}", "wave_last_point": f"{tail:.2e}", "wave_end_ns": round(float(t[-1]), 1), "undershoot": round(float(h[32].min()), 4),
                     "sample_sum": round(float(h[32].sum()), 4),
                     "interp_err": f"{np.max(np.abs(h - hc)):.2e}", "round_err": f"{np.max(np.abs(q / 2 ** FB - h)):.2e}"})
        print(rows[-1])
    with open(os.path.join(HERE, "summary.csv"), "w", newline="\n") as o:
        w = csv.DictWriter(o, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    main()
