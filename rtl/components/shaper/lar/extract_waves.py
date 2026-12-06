"""One LAr physics pulse per layer (15), high gain: the ring-averaged RTM wave of the Lorenzetti simulator.

Source: geometry/data/atlas_conditions_run4/lar_run4_pulses_by_ring.csv of the fork lucianomaf/lorenzetti, commit bf230e4
(https://github.com/lucianomaf/lorenzetti/blob/bf230e4/geometry/data/atlas_conditions_run4/lar_run4_pulses_by_ring.csv).
Lorenzetti builds it from the public ATLAS conditions only (its geometry/scripts/atlas_conditions_run4/ and NOTICE.md): per ring of
|eta| (sides A and C together; FCal in bands of |eta| 0.1), the RTM physics waves of run 520451 of every cell, each normalised to its
peak, peaks aligned, averaged, with zero area and peak 1, every 0.5 ns.

Choice (approved by Luciano on 2026-12-06, replacing the single channel of 2026-12-01): per layer, the ring that holds the |eta| of the
channel used before (ETA below: the middle ring of side A of the layer, chosen on 2026-12-01; for the FCal, the band of 0.1 that holds it);
the ring average is taken as it is, with its zero area, so that HITS has the pulse of the Lorenzetti free-running generator.
Output: OUT/<layer>.csv (t_ns, amplitude, peak = 1) and OUT/manifest.json.
Usage: python extract_waves.py <lar_run4_pulses_by_ring.csv> <OUT>
"""
import csv
import json
import os
import sys

import numpy as np

SRC, OUT = sys.argv[1:3]
LAYERS = ["EMB_PS", "EMB_1", "EMB_2", "EMB_3", "EMEC_PS", "EMEC_1", "EMEC_2", "EMEC_3",
          "HEC_0", "HEC_1", "HEC_2", "HEC_3", "FCal_1", "FCal_2", "FCal_3"]
ETA = {"EMB_PS": 0.7625, "EMB_1": 0.707812, "EMB_2": 0.7125, "EMB_3": 0.675, "EMEC_PS": 1.6625, "EMEC_1": 1.835417, "EMEC_2": 2.0375,
       "EMEC_3": 2.025, "HEC_0": 2.25, "HEC_1": 2.15, "HEC_2": 2.25, "HEC_3": 2.35, "FCal_1": 4.019694, "FCal_2": 4.034869,
       "FCal_3": 4.064597}
csv.field_size_limit(10 ** 8)
rows = [r for r in csv.DictReader(open(SRC)) if r["gain"] == "high"]
os.makedirs(OUT, exist_ok=True)
man = {"source": {"repository": "https://github.com/lucianomaf/lorenzetti", "commit": "bf230e4",
                  "file": "geometry/data/atlas_conditions_run4/lar_run4_pulses_by_ring.csv", "gain": "high",
                  "pulse": "ring average of the RTM physics waves of run 520451, zero area, peak 1"}, "layers": {}}
for lay in LAYERS:
    rs = sorted((r for r in rows if r["layer"] == lay), key=lambda r: float(r["abs_eta_min"]))
    lo = np.array([float(x["abs_eta_min"]) for x in rs])
    hi = np.array([float(x["abs_eta_max"]) for x in rs])
    d = np.where((ETA[lay] >= lo) & (ETA[lay] <= hi), 0.0, np.minimum(abs(ETA[lay] - lo), abs(ETA[lay] - hi)))
    r = rs[int(np.argmin(d))]
    assert d.min() < 1e-3, (lay, d.min())
    w = np.array([float(x) for x in r["wave"].split()])
    dt = float(r["dt_ns"])
    t = float(r["t_start_ns"]) + dt * np.arange(len(w))
    w = w / w.max()
    with open(os.path.join(OUT, f"{lay}.csv"), "w", newline="\n") as o:
        o.write("t_ns,amplitude\n")
        for a, b in zip(t, w):
            o.write(f"{a:.4f},{b:.7g}\n")
    man["layers"][lay] = {"abs_eta_channel_before": ETA[lay], "ring": int(r["ring"]), "abs_eta_min": float(r["abs_eta_min"]), "abs_eta_max": float(r["abs_eta_max"]),
                          "rings_in_layer": len(rs), "n_cells": int(r["n_cells"]), "n_used": int(r["n_used"]),
                          "t_peak_spread_ns": float(r["t_peak_std_ns"]), "dt_ns": dt, "n_points": len(w),
                          "t_peak_ns": float(t[np.argmax(w)]), "min": float(w.min()), "last": float(w[-1]),
                          "area_ns": float(w.sum() * dt)}
    print(lay, man["layers"][lay], flush=True)
json.dump(man, open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
print("done", flush=True)
