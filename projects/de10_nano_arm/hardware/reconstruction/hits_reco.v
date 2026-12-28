`timescale 1ns/100ps

// ---------------------------------------------------------------------------
// BASELINE-CORRECTION SELECTION (synthesis-time)
//
// Uncomment the line below to build with the adaptive baseline estimator
// instead of the PZC, or define USE_BASELINE_EST externally without touching
// this file:
//
//   Quartus : set_global_assignment -name VERILOG_MACRO "USE_BASELINE_EST=1"
//
// The `define line below ships commented out, so an external define always wins.
//
//   default (undefined) : pzc_ped_track       - pole-zero cancellation + pedestal
//                                               tracking (the FPGA firmware port)
//   USE_BASELINE_EST    : baseline_estimator  - fast level tracker + slow
//                                               per-BCID shape, anchored on the
//                                               bunch-train mask (F14)
//
// Only ONE of them is instantiated; both drive `pzc_out`.
//
// ⚠️⚠️ THE TWO OUTPUTS ARE NOT ON THE SAME SCALE. The PZC output carries a gain
// of (M_FACTOR+1) = 1936: io_out = (M+1)*(in-ped) + accumulator. The estimator
// output is in ADC counts (gain 1). Divide pzc_out by (PZC_M_FACTOR+1) before
// comparing the two. Plotting them together without this makes the PZC look
// 1936x noisier, which is an artifact.
//
// ⚠️ The regression simulates pzc_ped_track alone (build pzc, testbench
// verification/testbenches/pzc_tb.v, since 2026-12-11; build pzc_31_gaps); this wrapper and the
// estimator are not simulated since 2026-10-21, and their old testbench and
// goldens (pzc*, est) are at tag last-with-reconstruction.
//
// ⚠️⚠️ SHAPER COMBINATIONS: every estimator parameter below that is marked
// MEASURED (EST_LATENCY, EST_K_EMPTY, EST_N_ANCHORS/recip.mem, EST_IA_INIT) was
// measured for the FENICS shaper (the simulator default). Combining USE_BASELINE_EST with the
// CSA+CR-4RC shaper (or the legacy one) compiles and runs, but is silently
// MIS-ANCHORED: the CSA pulse has a different latency (5 cycles vs 7) and does
// not vanish at gap+13 (about 1.5% of the peak remains, since it decays
// geometrically instead of ending with a FIR head), so anchors carry pulse
// residue and bias the baseline. No error is raised anywhere; the FENICS+estimator
// build was the only one with a golden (hits_reco_tb_golden_est.vcd).
// Re-calibrating for another shaper is a measurement campaign, not a
// parameter tweak (F15 recipe): changing K_EMPTY changes the anchor count,
// which regenerates recip.mem / EST_N_ANCHORS and re-measures EST_IA_INIT.
// ---------------------------------------------------------------------------
//`define USE_BASELINE_EST

// Test composition: HITS simulator core + baseline correction under test.
//
// The PZC (pole-zero cancellation) is NOT part of the simulator; it is a
// downstream reconstruction stage being validated with the synthesized pulse
// train. This thin wrapper feeds the digitized simulator output (shaper_clip)
// into the PZC and exposes both the simulator probes and the PZC outputs.
//
// It keeps the exact port interface of the standalone top it replaced, so the
// board top (de10_nano_soc_ghrd.v) and the testbench are unchanged.
module hits_reco
#(
	parameter RNG_TYPE = "xoshiro",   // random generator of the simulator (rtl/components/random/rng.v)
	parameter RAND_BITS_HITS = 7,
	parameter OCC_BYPASS = 0,
	parameter BUNCH_MEM = "bunch_train_mask.mif",
	parameter BUNCH_POS = 3564,
	parameter BUNCH_TRAIN_ACTIVE = 1,
	parameter RAND_BITS_ENG = 10,
	parameter ENG_OUT_BITS = 13,
	parameter CLIP_OUT_BITS = ENG_OUT_BITS-1,
	parameter SHAPER_OUT_BITS = ENG_OUT_BITS+16+1,
	parameter PZC_OUT_BITS = CLIP_OUT_BITS+1+16,
	parameter MEM_ENG_SIZE = 2**10,
	parameter MEM_ENG0 = "energy_icdf_paper_0.mif",
	parameter MEM_ENG1 = "energy_icdf_paper_1.mif",
	parameter MEM_ENG2 = "energy_icdf_paper_2.mif",
	parameter MEM_ENG0_THRESH = 1001,
	parameter MEM_ENG1_THRESH = 985,
	parameter RAND_BITS_NOISE = 10,
	parameter NOISE_OUT_BITS = 17,
	parameter MEM_NOISE_SIZE = 2**10,
`ifdef USE_NOISE_SIGMA8                  // see rtl/hits.v
	parameter MEM_NOISE0 = "noise_s8_icdf0.mif",
	parameter MEM_NOISE1 = "noise_s8_icdf1.mif",
	parameter MEM_NOISE2 = "noise_s8_icdf2.mif",
	parameter MEM_NOISE_BITS = 16,      // 16-bit entries, 2^-10 ADC
	parameter MEM_NOISE_FRAC = 10,
`else
	parameter MEM_NOISE0 = "noise_s4_icdf0.mif",
	parameter MEM_NOISE1 = "noise_s4_icdf1.mif",
	parameter MEM_NOISE2 = "noise_s4_icdf2.mif",
	parameter MEM_NOISE_BITS = 10,      // 10-bit entries, 2^-5 ADC (one M10K each)
	parameter MEM_NOISE_FRAC = 5,
`endif
	parameter MEM_NOISE0_THRESH = 1007,
	parameter MEM_NOISE1_THRESH = 1007,
`ifdef USE_NOISE_SIGMA8                  // see rtl/hits.v
	parameter NOISE_TYPE = "tables",
`elsif USE_NOISE_TABLES
	parameter NOISE_TYPE = "tables",
`else
	parameter NOISE_TYPE = (RNG_TYPE == "xoshiro") ? "gauss" : "tables",
`endif
	parameter MEM_SEG = "energy_seg_default.mif",
	parameter MEM_GAUSS = "noise_gauss_s4.mif",
	parameter PZC_M_FACTOR = 1935,           // zero on the 48.4 us pole of the FENICS shaper
	parameter PZC_COLLISION_TYPE = "2017",   // filling scheme, must match BUNCH_MEM (list in pzc_ped_track.v)
	// --- adaptive baseline estimator (USE_BASELINE_EST) ---
	parameter EST_FRAC       = 6,             // fractional bits of level and shape
	parameter EST_FRAC_I     = 6,             // fractional bits of the interp accumulator
	parameter EST_K_LEVEL    = 4,             // level memory: 2^K anchors (~2.2 us)
	parameter EST_K_SHAPE    = 8,             // shape memory: 2^K orbits  (~22.8 ms)
	parameter EST_N_ANCHORS      = 654,           // anchors per orbit (from the MASK)
	parameter EST_WS         = 14,            // shape word width
	parameter EST_K_EMPTY    = 13,            // empty slots before a sample is an anchor
	// ⚠️ Tracks the SHAPER latency (FENICS latency minus 1): it was 2, became 3
	// when the FENICS shaper gained an output pipeline stage (01_Timing_40MHz,
	// 2026-07-21), and 6 when it gained three more stages on 2026-10-01
	// (FENICS latency 7). Re-measure
	// if the shaper latency changes again (F15 recipe: correlate event_bt with
	// shaper_out, and check the ADC mean vs distance-since-last-filled-slot).
	parameter EST_LATENCY   = 6,             // shaper pipeline delay, in samples
	parameter EST_RECIP_MEM  = "recip.mem",   // reciprocal ROM (depends on the MASK)
	parameter EST_S_INIT_MEM = "",            // preloaded shape ("" = start from zero)
	parameter signed [31:0] EST_L_INIT = 0,   // preloaded level, in the FRAC grid
	// ⚠️⚠️ MEASURED, not chosen. `ia` free-runs on anchors and assumes exactly
	// EST_N_ANCHORS of them per orbit, which holds in steady state — but NOT in the
	// FIRST orbit: reset truncates the anchor block that straddles the orbit
	// boundary, so that orbit yields 640 anchors instead of 654 and `ia` is left
	// permanently out of phase.
	// With the wrong phase recip[ia] is another anchor's gap, and since 631 of
	// the 654 gaps have N = 1, the ramp blows up in the 23 LONG gaps: measured
	// with EST_IA_INIT = 0, recip matched the real gap in 93% of anchors but in
	// 0 of 230 long gaps (read 65536, the N=1 reciprocal, where 712 was due).
	// ⚠️ The error is INVISIBLE AT THE ANCHORS — `acc` is reloaded there — so a
	// metric that only samples anchors cannot see it. Do not sweep this
	// parameter against such a metric; check recip[ia] against the measured gap
	// instead (verificar_fase.py in the F15 vault). It was 12, measured while
	// the testbench released reset in a race with the clock edge, so the
	// estimator left reset one cycle after the simulator. Since 2026-09-26 both
	// leave it together, and 12 gave 0 of 230 long gaps; re-measured on
	// 2026-10-01: 11 gives 6539 of 6539 anchors and 230 of 230 long gaps.
	parameter integer EST_IA_INIT = 11        // anchor-index phase (MEASURED)
)
(
	input clk, rst,
	input [15:0] occupancy,                // hit probability occupancy/65536 (rtl/components/hit_generation/hit_generator.v)
	input signed [ENG_OUT_BITS-1:0] offset,
	output hits_out, bt_mask_out,
	output [ENG_OUT_BITS-1:0] energy_out, event_bt, event_all,
	output signed [SHAPER_OUT_BITS-1:0] shaper_out,
	output signed [SHAPER_OUT_BITS-1:0] shaper_corrupted,
	output [CLIP_OUT_BITS-1:0] shaper_clip,
	output signed [NOISE_OUT_BITS-1:0] noise_out,
	output signed [CLIP_OUT_BITS+1-1:0] pedestal_out,
	output signed [PZC_OUT_BITS-1:0] pzc_out
);


// HITS simulator core (rtl/hits/hits_core.v) — everything up to the digitized ADC
// sample, with its configuration inputs tied to the parameters of this wrapper (the
// variant hits with everything fixed, which did this before 2026-10-21, is gone).
// No phase: PHASE0 and SIGMA_PS keep their defaults, 0.
localparam integer ORBIT_LAST = BUNCH_POS - 1;

hits_core
#(
	.RNG_TYPE(RNG_TYPE),
	.RAND_BITS_HITS(RAND_BITS_HITS),
	.BUNCH_MEM(BUNCH_MEM),
	.BUNCH_POS(BUNCH_POS),
	.RAND_BITS_ENG(RAND_BITS_ENG),
	.ENG_OUT_BITS(ENG_OUT_BITS),
	.CLIP_OUT_BITS(CLIP_OUT_BITS),
	.SHAPER_OUT_BITS(SHAPER_OUT_BITS),
	.MEM_ENG_SIZE(MEM_ENG_SIZE),
	.MEM_ENG0(MEM_ENG0),
	.MEM_ENG1(MEM_ENG1),
	.MEM_ENG2(MEM_ENG2),
	.MEM_ENG0_THRESH(MEM_ENG0_THRESH),
	.MEM_ENG1_THRESH(MEM_ENG1_THRESH),
	.RAND_BITS_NOISE(RAND_BITS_NOISE),
	.NOISE_OUT_BITS(NOISE_OUT_BITS),
	.MEM_NOISE_SIZE(MEM_NOISE_SIZE),
	.MEM_NOISE0(MEM_NOISE0),
	.MEM_NOISE1(MEM_NOISE1),
	.MEM_NOISE2(MEM_NOISE2),
	.MEM_NOISE_BITS(MEM_NOISE_BITS),
	.MEM_NOISE_FRAC(MEM_NOISE_FRAC),
	.MEM_NOISE0_THRESH(MEM_NOISE0_THRESH),
	.MEM_NOISE1_THRESH(MEM_NOISE1_THRESH),
	.NOISE_TYPE(NOISE_TYPE),
	.MEM_SEG(MEM_SEG),
	.MEM_GAUSS(MEM_GAUSS)
) core
(
	.clk(clk),
	.rst(rst),
	.occupancy(occupancy),
	.offset(offset),
	.occ_bypass(OCC_BYPASS != 0),
	.train_active(BUNCH_TRAIN_ACTIVE != 0),
	.orbit_last(ORBIT_LAST[$clog2(BUNCH_POS)-1:0]),
	.phase0(6'sd0),
	.sigma_k(16'd0),
	.mem_we(1'b0),
	.mem_sel(3'd0),
	.mem_addr(12'd0),
	.mem_wdata(210'd0),
	.hits_out(hits_out),
	.bt_mask_out(bt_mask_out),
	.energy_out(energy_out),
	.event_bt(event_bt),
	.event_all(event_all),
	.shaper_out(shaper_out),
	.shaper_corrupted(shaper_corrupted),
	.shaper_clip(shaper_clip),
	.noise_out(noise_out)
);


`ifdef USE_BASELINE_EST
// Adaptive baseline estimator under test (reconstruction/baseline_estimator/)
// — F14 of the Reconstrucao_Energia vault. Fast level tracker on the anchors
// plus a slow per-BCID shape, interpolated between anchors by a slope
// accumulator.
// Both forgetting factors ARE the shifts: lambda = 1 - 2^-K.
//
// ⚠️ Scale: output is in ADC counts (gain 1), unlike the PZC (gain M+1).
// ⚠️ EST_RECIP_MEM depends on the bunch-train MASK: change the fill pattern
// and the ROM must be regenerated (modelo_etapa2.py in the vault).
wire anchor;

anchor_generator
#(
	.K_EMPTY(EST_K_EMPTY),
	.LATENCY(EST_LATENCY)
)ga
(
	.clk(clk),
	.rst(rst),
	.bt_mask(bt_mask_out),
	.anchor(anchor)
);

wire signed [CLIP_OUT_BITS+1-1:0] est_y;

baseline_estimator
#(
	.BITS_IN(CLIP_OUT_BITS+1),
	.FRAC(EST_FRAC),
	.FRAC_I(EST_FRAC_I),
	.K_LEVEL(EST_K_LEVEL),
	.K_SHAPE(EST_K_SHAPE),
	.N_ANCHORS(EST_N_ANCHORS),
	.WS(EST_WS),
	.RECIP_MEM(EST_RECIP_MEM),
	.S_INIT_MEM(EST_S_INIT_MEM),
	.L_INIT(EST_L_INIT),
	.IA_INIT(EST_IA_INIT)
)est
(
	.clk(clk),
	.rst(rst),
	.valid(1'b1),
	.x({1'd0,shaper_clip}),
	.anchor(anchor),
	.y(est_y),
	.correction(pedestal_out)             // the tracked baseline, same role as `pedestal`
);

// sign-extend into the shared correction-output port
assign pzc_out = {{(PZC_OUT_BITS-(CLIP_OUT_BITS+1)){est_y[CLIP_OUT_BITS]}}, est_y};

`else
// PZC under test (reconstruction/pzc/) — consumes the digitized ADC sample.
pzc_ped_track
#(
	.NBITS_IN(CLIP_OUT_BITS+1),        // input data width
	.NBITS_OUT(PZC_OUT_BITS),          // output data width
	.M_FACTOR(PZC_M_FACTOR),           // PZC M factor
	.COLLISION_TYPE(PZC_COLLISION_TYPE) // filling scheme of the bunch train
)pzc_zero
(
	.clk(clk),
	.rst(rst),
	.bt_mask_out(bt_mask_out),
	.in({1'd0,shaper_clip}),
	.pedestal(pedestal_out),
	.io_out(pzc_out)
);
`endif

endmodule
