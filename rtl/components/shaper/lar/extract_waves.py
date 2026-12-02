"""One RTM physics wave per LAr layer (15), high gain, from public sources only.

Choice (approved by Luciano on 2026-12-01, issue nipscernlab/hits#46): per layer, the ring of the middle |eta| (side A); in it, the cell
of phi index 0 (or the next phi) whose wave ends below 5% of its peak and whose peak time is within 10 ns of the median of the ring.
FCal completed after its 156 ns by the LArPileupShape of the channel (lar.fcal_tail). The raw channel, no forced zero area.
Output: OUT/<layer>.csv (t_ns, amplitude, peak = 1) and OUT/manifest.json.
Usage: LZT_COND_WORK=~/lar_rtm_familia CVMFS_ROOT=/cvmfs python3 extract_waves.py <readers dir> <lorenzetti_lar_cells.csv> <OUT>
"""
import json
import os
import sys

import numpy as np
import uproot

RD, CELLS, OUT = sys.argv[1:4]
sys.path.insert(0, RD)
import lar  # noqa: E402
from sources import load  # noqa: E402

os.makedirs(OUT, exist_ok=True)
src = load()
off_data = lar.cabling("COOLONL_LAR/CONDBR2", src["lar_cabling_data"]["tag"], src["data_run"])
off_mc = lar.cabling("COOLOFL_LAR/OFLP200", src["lar_cabling_mc"]["tag"], src["mc_run"])
rank = lar.febs(lar.file_of(src["lar_febs"]["refs"]))
eta_lzt = {}
for ln in open(CELLS).read().splitlines()[1:]:
    p = ln.split(",")
    eta_lzt[int(p[0]) >> 32] = abs(float(p[5]))
M = src["lar_mc"]
ramp = lar.read_subset(lar.file_of(M["Ramp"]["refs"]), "ConditionsContainerLArRampSubset_p1",
                       [("m_vRamp", "f4", "m_vRampSize"), ("m_vRampSize", "size", None)], entry=0)[0][2]
rep = lar.representatives(ramp, rank, off_mc)
shape = {g: d for _c, g, d in lar.read_subset(lar.file_of(src["pileup_shape"]["refs"]), "ConditionsContainerLArShapeSubset_p1",
                                               [("m_vShape", "f4", "m_vShapeSize"), ("m_vShapeDer", "f4", "m_vShapeDerSize"),
                                                ("m_vShapeSize", "size", None), ("m_vShapeDerSize", "size", None)])}
print("cabling and pileup shape: done", flush=True)

WAVE = [("m_dt", "f4", 1), ("m_vAmplitudes", "f4", "m_samples"), ("m_vErrors", "f4", "m_samples"), ("m_vTriggers", "i4", "m_samples"),
        ("m_flag", "u4", 1), ("m_timeOffset", "i4", 1), ("m_samples", "size", None)]
waves = {}   # cell id -> (dt, wave), high gain, side A
by_file = {}
for ch, (path, cnt, entry) in src["rtm"]["refs"].items():
    by_file.setdefault((path, cnt), {})[entry] = int(ch)
for (path, cnt), entries in by_file.items():
    br = uproot.open(path)[cnt][cnt.replace("ConditionsContainer", "").replace("CollectionTree", "")]
    if len(br.keys()) > 0:
        rows = [r for i, r in enumerate(lar.read_split(path, cnt)) if i in entries]
    else:
        rows = [(c, g, {fc: (float(v["m_dt"][0]), v["m_vAmplitudes"]) for fc, v in d.items()})
                for i, (c, g, d) in enumerate(lar.read_subset(path, cnt, WAVE)) if i in entries]
    for c, g, d in rows:
        if g != 0:
            continue
        for (f, chn), (dt, w) in d.items():
            x = int(off_data[128 * rank[int(f)] + chn])
            if x == 0xFFFFFFFF:
                continue
            cf = lar.campos(x)
            if cf is None or cf[1] != 1:
                continue
            w = np.asarray(w, float)
            if cf[0] == "FCAL":
                w = lar.fcal_tail(w, dt, np.asarray(shape[0][lar.rep_of(rep, x)]["m_vShape"], float))
            waves[x] = (float(dt), w[:int(np.isfinite(w).sum())])
    print(f"{os.path.basename(path)}: done, {len(waves)} waves", flush=True)

# rings of side A per layer
rings = {}
for x in waves:
    d, s, b, smp, rg, e, p = lar.campos(x)
    if x not in eta_lzt:
        continue
    lay = lar.layer(d, b, smp)
    key = (rg, e) if d != "FCAL" else int(np.floor(eta_lzt[x] / 0.1))
    rings.setdefault(lay, {}).setdefault(key, []).append(x)

LAYERS = ["EMB_PS", "EMB_1", "EMB_2", "EMB_3", "EMEC_PS", "EMEC_1", "EMEC_2", "EMEC_3",
          "HEC_0", "HEC_1", "HEC_2", "HEC_3", "FCal_1", "FCal_2", "FCal_3"]
man = {"source": {"folder": src["rtm"]["folder"], "tag": src["rtm"]["tag"], "run": src["data_run"], "gain": "high",
                  "fcal_tail": src["pileup_shape"]["tag"]}, "layers": {}}
for lay in LAYERS:
    rs = rings[lay]
    eta_of = {k: float(np.median([eta_lzt[x] for x in v])) for k, v in rs.items()}
    ks = sorted(rs, key=lambda k: eta_of[k])
    km = ks[len(ks) // 2]
    info = []
    for x in rs[km]:
        dt, w = waves[x]
        ip = int(np.argmax(w))
        ok = w[ip] > 0 and abs(w[-1] / w[ip]) <= 0.05
        info.append((x, ip * dt, ok))
    med = float(np.median([t for _, t, ok in info if ok]))
    good = [(lar.campos(x)[6], x) for x, t, ok in info if ok and abs(t - med) <= 10.0]
    phi, x = sorted(good)[0]
    dt, w = waves[x]
    w = w / w.max()
    t = np.arange(len(w)) * dt
    with open(os.path.join(OUT, f"{lay}.csv"), "w", newline="\n") as o:
        o.write("t_ns,amplitude\n")
        for a, b_ in zip(t, w):
            o.write(f"{a:.4f},{b_:.7g}\n")
    man["layers"][lay] = {"cell_id": x, "abs_eta": round(eta_lzt[x], 6), "phi_index": int(phi), "ring_cells": len(rs[km]),
                          "rings_in_layer": len(ks), "dt_ns": dt, "n_points": len(w), "t_peak_ns": float(t[np.argmax(w)]),
                          "ring_median_peak_ns": med, "min": float(w.min()), "last": float(w[-1])}
    print(lay, man["layers"][lay], flush=True)
json.dump(man, open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
print("done", flush=True)
