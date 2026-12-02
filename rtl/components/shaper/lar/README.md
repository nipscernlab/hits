# The LAr pulses

The tables of `shaper_lar.v` (macro `USE_SHAPER_LAR`): the physics pulse of the ATLAS
liquid-argon calorimeter, one channel per region, 15 regions. The region is chosen at
synthesis by the parameter `LAR_REGION` of `hits` (default `EMB_2`). Issue #46.

| File | What it holds |
|---|---|
| `waves/<region>.csv` | the measured wave: `t_ns`, amplitude with the peak at 1 |
| `waves/manifest.json` | the source and, per region, the cell and its wave |
| `shaper_lar_<region>.mif` | the 64 phases × 32 taps of the region, for `shaper_lar.v` |
| `summary.csv` | per region: the peak, the undershoot, and the error of the table |
| `extract_waves.py` | extracts the waves from the public conditions |
| `make_lar.py` | builds the `.mif` files and `summary.csv` from the waves |

## Where the waves come from

Each wave is the RTM physics wave (Response Transformation Method) of one channel, as
the LAr calibration publishes it in the ATLAS conditions database:

- folder `/LAR/ElecCalibOfl/PhysWaves/RTM`;
- tag `LARElecCalibOflPhysWavesRTM-RUN2-UPD3-00`;
- run 520451;
- high gain.

The wave is measured every 1.04 ns (FCal: 1 ns) up to 797 ns (FCal: 767 ns).

The FCal waves stop at 156 ns. After that, the pulse goes on with the 32 samples, at
25 ns, of the `LArPileupShape` of the same channel (tag
`LARElecCalibOflLArPileupShape-RUN2-2018`). They are scaled to the measured wave by
least squares, as the Lorenzetti simulator builds its FCal pulse.

Everything is public and needs no CERN account. `extract_waves.py` reads it without
Athena, through:

- the public Frontier server of COOL, for the tag and the POOL files;
- the CernVM-FS repository `atlas-condb.cern.ch`, for the waves;
- the readers `lar.py` and `sources.py` of `geometry/scripts/atlas_conditions_run4/`
  in the fork `lucianomaf/lorenzetti` (commit `bf230e4`).

It runs where CVMFS is mounted (WSL here) and reads about 1.5 GB:

```
LZT_COND_WORK=<work> CVMFS_ROOT=/cvmfs python3 sources.py         # once: <work>/sources.json
LZT_COND_WORK=<work> CVMFS_ROOT=/cvmfs python3 extract_waves.py <readers> <lorenzetti_lar_cells.csv> waves
python make_lar.py
```

## The channel of each region

Each region is represented by one channel, chosen as follows (approved by Luciano on
2026-12-01):

1. The rings of side A of the layer are sorted by |η|, and the one in the middle is
   taken.
2. In that ring, the cell is the one at φ index 0, or the next one in φ that passes the
   cuts of the Lorenzetti tables:
   - its wave ends below 5% of its peak;
   - its peak lies within 10 ns of the median of the ring.
3. The channel is used raw: no forced zero area, no average over the ring.

`waves/manifest.json` records, for each region, the cell identifier, its |η|, the
number of cells in its ring, and the minimum and last point of its wave.

| Region | \|η\| | Region | \|η\| | Region | \|η\| |
|---|---|---|---|---|---|
| EMB_PS | 0.76 | EMEC_PS | 1.66 | HEC_0 | 2.25 |
| EMB_1 | 0.71 | EMEC_1 | 1.84 | HEC_1 | 2.15 |
| EMB_2 | 0.71 | EMEC_2 | 2.04 | HEC_2 | 2.25 |
| EMB_3 | 0.68 | EMEC_3 | 2.03 | HEC_3 | 2.35 |
| | | | | FCal_1 | 4.02 |
| | | | | FCal_2 | 4.03 |
| | | | | FCal_3 | 4.06 |

## The table

Tap k of phase j is the wave at

    t = t_peak + (k − 2)·25 ns − φ,   φ = (j − 32)·25/64 ns,

by linear interpolation of the measured wave, and 0 outside it:

- phase 32 puts tap 2 on the peak, which is 1;
- φ > 0 means the hit arrives later;
- 32 taps cover 800 ns, the whole measured wave.

A tap is `round(h · 2^16)` in 18-bit two's complement. One line of the `.mif` holds one
phase in binary, tap 0 in the low bits.

What `summary.csv` reports, per region:

| Column | What it is | Value |
|---|---|---|
| `lost_head` | the part of the pulse that falls before tap 0, in the worst phase | below 1.2e-3 of the peak |
| `wave_last_point` | the last measured point, the tail the measurement cuts | below 1.6e-3 |
| `interp_err` | linear minus cubic interpolation of the same wave, the error of the 1 ns grid | 2.4e-4 to 1.4e-3 of the peak |
| `round_err` | the rounding of the taps | 7.6e-6 |
| `undershoot` | the undershoot | −0.16 to −0.24 (EM and HEC), −0.49 to −0.61 (FCal) |
| `sample_sum` | the sum of the samples at phase 32 | see below |

The sum of the samples is within ±0.03 for EM and HEC, but −0.19, 0.17 and 0.55 for
the three FCal layers. The FCal pulse is fast and bipolar, so its 25 ns samples do not
add to zero, and its tail after 156 ns is the scaled pileup shape. Nothing forces the
area to zero, so the baseline of a busy FCal channel moves with the occupancy, as the
sum says.
