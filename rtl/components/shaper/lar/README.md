# The LAr pulses

The tables of `shaper_lar.v` (macro `USE_SHAPER_LAR`): the physics pulse of the ATLAS
liquid-argon calorimeter, one ring average per region, 15 regions. The region is chosen at
synthesis by the parameter `LAR_REGION` of `hits` (default `EMB_2`). Issues #46 and #48 (ring average since 2026-12-06).

| File | What it holds |
|---|---|
| `waves/<region>.csv` | the wave of the region: `t_ns`, amplitude with the peak at 1 |
| `waves/manifest.json` | the source and, per region, the ring and its wave |
| `shaper_lar_<region>.mif` | the 64 phases × 32 taps of the region, for `shaper_lar.v` |
| `summary.csv` | per region: the peak, the undershoot, and the error of the table |
| `extract_waves.py` | takes the ring waves from the Lorenzetti table |
| `make_lar.py` | builds the `.mif` files and `summary.csv` from the waves |

## Where the waves come from

Each wave is the pulse that the Lorenzetti free-running generator uses for the ring of
the region: the average, over the cells of one ring of |η|, of the RTM physics waves
(Response Transformation Method) that the LAr calibration publishes in the ATLAS
conditions database (folder `/LAR/ElecCalibOfl/PhysWaves/RTM`, run 520451, high gain).
Lorenzetti builds it from public sources only, and HITS takes it as it is, from the file
`geometry/data/atlas_conditions_run4/lar_run4_pulses_by_ring.csv` of the fork
[`lucianomaf/lorenzetti`](https://github.com/lucianomaf/lorenzetti), commit `bf230e4`
(how it is made: `geometry/scripts/atlas_conditions_run4/` and `NOTICE.md` there).

What Lorenzetti does, per ring (sides A and C together; FCal in bands of |η| 0.1):

- each cell wave is normalised to its peak, and the peaks are aligned;
- waves that end above 5% of their peak, or peak more than 10 ns from the median of
  the ring, are left out;
- the rest are averaged on a 0.5 ns grid;
- a constant is subtracted over the window so that the area is zero, and the peak is
  brought back to 1.

```
python extract_waves.py <lar_run4_pulses_by_ring.csv> waves
python make_lar.py
```

## The ring of each region

Approved by Luciano on 2026-12-06. It replaces the single raw channel of 2026-12-01, so
that HITS has the pulse of the Lorenzetti generator.

Each region takes the ring that holds the |η| of the channel it used before: the middle
ring of side A of the layer, sorted by |η|. In the FCal, it is the band of 0.1 that
holds it.

`waves/manifest.json` records, for each region:

- that |η|;
- the ring and its |η| range;
- the number of cells in the ring and how many entered the average;
- the spread of their peak times;
- the minimum, the last point and the area of the wave.

| Region | \|η\| | Region | \|η\| | Region | \|η\| |
|---|---|---|---|---|---|
| EMB_PS | 0.76 | EMEC_PS | 1.66 | HEC_0 | 2.25 |
| EMB_1 | 0.71 | EMEC_1 | 1.84 | HEC_1 | 2.15 |
| EMB_2 | 0.71 | EMEC_2 | 2.04 | HEC_2 | 2.25 |
| EMB_3 | 0.68 | EMEC_3 | 2.03 | HEC_3 | 2.35 |
| | | | | FCal_1 | 4.0 to 4.1 |
| | | | | FCal_2 | 4.0 to 4.1 |
| | | | | FCal_3 | 4.0 to 4.1 |

## The table

Tap k of phase j is the wave at

    t = t_peak + (k − 2)·25 ns − φ,   φ = (j − 32)·25/64 ns,

by linear interpolation of the wave, and 0 outside it:

- phase 32 puts tap 2 on the peak, which is 1;
- φ > 0 means the hit arrives later;
- 32 taps cover 800 ns, the whole wave (about 790 ns long).

A tap is `round(h · 2^16)` in 18-bit two's complement. One line of the `.mif` holds one
phase in binary, tap 0 in the low bits.

What `summary.csv` reports, per region:

| Column | What it is | Value |
|---|---|---|
| `lost_head` | the part of the pulse that falls before tap 0, in the worst phase | below 6.3e-4 of the peak (EM and HEC); 4.8e-3 to 6.3e-3 (FCal) |
| `wave_last_point` | the last point of the wave, the tail the window cuts | below 6.3e-4 (EM and HEC); 4.6e-3 to 6.3e-3 (FCal) |
| `interp_err` | linear minus cubic interpolation of the same wave, the error of the 0.5 ns grid | 5.6e-5 to 2.5e-4 of the peak |
| `round_err` | the rounding of the taps | 7.6e-6 |
| `undershoot` | the undershoot | −0.16 to −0.24 (EM and HEC), −0.50 to −0.60 (FCal) |
| `sample_sum` | the sum of the samples at phase 32 | −0.006 to 0.023 |

The ring wave has zero area, so its 25 ns samples add to nearly zero in every region,
the FCal included.

In the FCal, the constant that makes the area zero leaves the wave at about 0.6% of the
peak at both ends of its window, before the rise and after 694 ns. HITS takes the pulse
as 0 outside the window, so a FCal hit carries a step of that size at both ends.
