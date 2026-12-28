`timescale 1ns/100ps

// FENICS shaper: the FENICS testbeam pulse as a 40 MHz filter.
//
// GENERATED from the FIR + IIR structure fitted to that pulse.
// Do not edit the coefficients by hand: rerun the generator instead
// (docs/develop/generated-files.md).
//
// Structure: a 13-tap FIR head for the 8 fast poles (tau 20-40 ns, which
// decay within 1-2 samples at 40 MHz) plus 5 IIR sections for the 6 slow
// poles. The FIR head exists because two fast poles carry residues of
// +527.97 and -527.79 that nearly cancel: summing them once at design time,
// in float64, keeps that cancellation out of the runtime datapath.
//
// First-order sections use the LEAKY form  y += k*(G*x - y). In steady state
// k*(G*x - y) = 0, so the DC gain is EXACTLY G no matter how coarsely k is
// quantized; quantizing k only shifts the time constant. That property is
// what lets the tau = 10.1 ms section IMPOSE a total DC gain of exactly
// zero (its G is computed last, after every other coefficient is quantized).
// Without it the simulator would produce a baseline sag that the real system
// does not have (-0.0167 at 5% occupancy).
//
// Second-order sections use the COUPLED (Gold-Rader) form with state (u,v).
// The naive delta form is unusable here: its DC gain depends on d1+d2, which
// is itself a cancellation (+4.75e-5 and -4.75e-5 for the 1.053 ms pair).
//
// ROUNDING: every product shift adds HALF = 2**(W_COEF-1) and every output
// shift adds half an LSB. A plain arithmetic shift is FLOOR, so a state
// parked just below zero would emit -1 LSB on every sample. Measured in
// steady state the difference is ~1e-10 of peak, so this is fixed-point
// hygiene rather than a fix for a real defect -- but it costs one adder per
// section, so it stays.
//
// All coefficients are 2-term CSD constants, so each constant multiply below
// synthesizes to two shifts and one add: no DSP blocks, no generic
// multipliers. Estimated cost: ~92 adders, about 1797 1-bit full adders.
//
// Validated in integer arithmetic against the floating-point pulse it was
// designed from: shape error 0.0258% of peak,
// steady-state DC gain -1.8e-07.
//
// NOTE: the sampling phase is FIXED at 1.4128 ns after the bunch crossing.
// This filter reproduces ONE phase. Arbitrary phases (jitter, TOF) would
// need a polyphase bank: N coefficient sets, same arithmetic.
(* multstyle = "logic" *) module shaper_fenics
#(
	parameter BITS_IN = 34,
	parameter G_OUT_LOG = 10
)
(
	input  clock, rst,
	input  signed [BITS_IN-1:0] in,
	output signed [BITS_IN+16:0] out
);

localparam integer W_COEF  = 30;   // coefficient fraction bits
localparam integer B_C     = 12;   // FIR tap fraction bits
localparam integer N_DELAY = 3;    // shared delay of the slow sections
// State width is sized PER SECTION: a section holds at most |G|*|x|*2**EX,
// so it needs (BITS_IN-1) + EX + ceil(log2|G|) + 1 bits, plus guard for the
// transient. A single uniform width overflows the tau = 10.1 ms section (the
// largest EX) at small BITS_IN, while wasting bits on the fast ones. In the
// HITS simulator BITS_IN is 13, which is exactly where that bites.
localparam signed [W_COEF:0] HALF = 1 <<< (W_COEF-1);

// ---------------------------------------------------------- FIR head -----
localparam signed [B_C+1:0] TAP00 = 0;
localparam signed [B_C+1:0] TAP01 = 0;
localparam signed [B_C+1:0] TAP02 = 0;
localparam signed [B_C+1:0] TAP03 = 1555;
localparam signed [B_C+1:0] TAP04 = 4101;
localparam signed [B_C+1:0] TAP05 = 1960;
localparam signed [B_C+1:0] TAP06 = 267;
localparam signed [B_C+1:0] TAP07 = -55;
localparam signed [B_C+1:0] TAP08 = -51;
localparam signed [B_C+1:0] TAP09 = -5;
localparam signed [B_C+1:0] TAP10 = -42;
localparam signed [B_C+1:0] TAP11 = -20;
localparam signed [B_C+1:0] TAP12 = -8;

reg signed [BITS_IN-1:0] d [0:12];
integer i;
always @(posedge clock or posedge rst) begin
	if (rst) begin
		for (i = 0; i < 13; i = i + 1) d[i] <= 0;
	end else begin
		d[0] <= in;
		for (i = 1; i < 13; i = i + 1) d[i] <= d[i-1];
	end
end

// PIPELINE STAGE 1 (2026-10-01): the FIR sums in registered partial sums, and
// every section registers its input product before the feedback loop, so
// the big constant multiplies (G of the closing section above all) leave the
// loop. Every component is delayed by exactly one sample: the shape is
// unchanged, out_new[n] = out_old[n-1]. Stage 3 at the output adds one more.
// The FIR head sums in 4 registered partial sums (2026-10-02; 2 until then),
// added in the next stage. Same integer result, shorter first stage.
// Since 2026-10-03 the taps are written as their CSD shift-adds (the TAPnn
// above are the same numbers), summed as an explicit tree of 3-input adders,
// and the rounding of fir_out enters one partial sum. Same integer result;
// with TAP*d each tap was a separate constant multiplier.
localparam signed [BITS_IN+B_C+4:0] FIR_HALF = 1 <<< (B_C-G_OUT_LOG-1);   // rounding of fir_out
wire signed [BITS_IN+B_C+4:0] fir_p0 =   // taps 3-4
	(((d[3] <<< 11) + (d[3] <<< 4) + (d[3] <<< 2)) + ((d[4] <<< 12) + (d[4] <<< 2) + d[4]) + (-(d[3] <<< 9) - d[3]));
wire signed [BITS_IN+B_C+4:0] fir_p1 =   // taps 5-6
	(((d[5] <<< 11) + (d[5] <<< 5) + (d[5] <<< 3)) + ((d[6] <<< 8) + (d[6] <<< 4) - (d[5] <<< 7)) + (-(d[6] <<< 2) - d[6]));
wire signed [BITS_IN+B_C+4:0] fir_p2 =   // taps 7-9
	(((d[7] <<< 3) + d[7] + (d[8] <<< 4)) + (d[8] - (d[7] <<< 6) - (d[8] <<< 6)) + (-(d[8] <<< 2) - (d[9] <<< 2)));
wire signed [BITS_IN+B_C+4:0] fir_p3 =   // taps 9-12
	((FIR_HALF - d[9] - (d[10] <<< 5)) + (-(d[10] <<< 3) - (d[10] <<< 1) - (d[11] <<< 4)) + (-(d[11] <<< 2) - (d[12] <<< 3)));
reg  signed [BITS_IN+B_C+4:0] fir_p0_r = 0, fir_p1_r = 0, fir_p2_r = 0, fir_p3_r = 0;
always @(posedge clock or posedge rst)
	if (rst) begin fir_p0_r <= 0; fir_p1_r <= 0; fir_p2_r <= 0; fir_p3_r <= 0; end
	else     begin fir_p0_r <= fir_p0; fir_p1_r <= fir_p1; fir_p2_r <= fir_p2; fir_p3_r <= fir_p3; end
// PIPELINE STAGE 0 (2026-10-01): the partial sums are added and registered once
// more, the same extra sample the slow sections take below.
reg  signed [BITS_IN+B_C+4:0] fir_acc = 0;
always @(posedge clock or posedge rst)
	if (rst) fir_acc <= 0; else fir_acc <= fir_p0_r + fir_p1_r + fir_p2_r + fir_p3_r;
// FIR taps are Q(B_C); bring them down to the Q(G_OUT_LOG) output scale.
wire signed [BITS_IN+16:0] fir_out = fir_acc >>> (B_C-G_OUT_LOG);   // FIR_HALF is in fir_p3

// ------------------------------- shared delay feeding the slow sections ---
// The pulse only starts at sample N_DELAY and the FIR head already carries
// those zeros in its taps. Feeding the slow sections with `in` directly
// advances them by N_DELAY samples: 0.13% error instead of ~1e-4%.
reg signed [BITS_IN-1:0] xd [0:2];
always @(posedge clock or posedge rst) begin
	if (rst) begin
		for (i = 0; i < 3; i = i + 1) xd[i] <= 0;
	end else begin
		xd[0] <= in;
		for (i = 1; i < 3; i = i + 1) xd[i] <= xd[i-1];
	end
end
wire signed [BITS_IN-1:0] xs = xd[2];
// PIPELINE STAGE 0 (2026-10-01): the closing section's G is not a 2-term CSD
// constant (it is computed last, to impose zero DC gain), so its product is
// split in two registered halves; every other section reads xs one sample
// later (xs_r), so all of them stay aligned. TOTAL LATENCY 7 SAMPLES.
reg  signed [BITS_IN-1:0] xs_r = 0;
always @(posedge clock or posedge rst)
	if (rst) xs_r <= 0; else xs_r <= xs;

// ---- leaky section 0: tau=16.6us
//      k = 1.464844e-03 (+2^-9 -2^-11)   G = -0.253906250
localparam integer EX_L0 = 14;
localparam signed [W_COEF+1:0] K_L0 = 1572864;
localparam signed [W_COEF+1:0] G_L0 = -272629760;
localparam integer WS_L0 = BITS_IN + EX_L0 + 4;
localparam integer WP_L0 = WS_L0 + W_COEF + 2;
reg  signed [WS_L0-1:0] acc_L0 = 0;
wire signed [WP_L0-1:0] tgt_L0 = (G_L0 * (xs_r <<< EX_L0) + HALF) >>> W_COEF;
reg  signed [WP_L0-1:0] tgt_L0_r = 0;   // pipeline stage 1
always @(posedge clock or posedge rst)
	if (rst) tgt_L0_r <= 0; else tgt_L0_r <= tgt_L0;
wire signed [WP_L0-1:0] inc_L0 = (K_L0 * (tgt_L0_r - acc_L0) + HALF) >>> W_COEF;
always @(posedge clock or posedge rst)
	if (rst) acc_L0 <= 0; else acc_L0 <= acc_L0 + inc_L0;
wire signed [BITS_IN+16:0] out_L0 =
	(acc_L0 + (1 <<< (EX_L0-G_OUT_LOG-1))) >>> (EX_L0-G_OUT_LOG);

// ---- leaky section 1: tau=48.4us
//      k = 5.187988e-04 (+2^-11 +2^-15)   G = -1.992187500
localparam integer EX_L1 = 15;
localparam signed [W_COEF+1:0] K_L1 = 557056;
localparam signed [W_COEF+1:0] G_L1 = -2139095040;
localparam integer WS_L1 = BITS_IN + EX_L1 + 4;
localparam integer WP_L1 = WS_L1 + W_COEF + 2;
reg  signed [WS_L1-1:0] acc_L1 = 0;
wire signed [WP_L1-1:0] tgt_L1 = (G_L1 * (xs_r <<< EX_L1) + HALF) >>> W_COEF;
reg  signed [WP_L1-1:0] tgt_L1_r = 0;   // pipeline stage 1
always @(posedge clock or posedge rst)
	if (rst) tgt_L1_r <= 0; else tgt_L1_r <= tgt_L1;
wire signed [WP_L1-1:0] inc_L1 = (K_L1 * (tgt_L1_r - acc_L1) + HALF) >>> W_COEF;
always @(posedge clock or posedge rst)
	if (rst) acc_L1 <= 0; else acc_L1 <= acc_L1 + inc_L1;
wire signed [BITS_IN+16:0] out_L1 =
	(acc_L1 + (1 <<< (EX_L1-G_OUT_LOG-1))) >>> (EX_L1-G_OUT_LOG);

// ---- leaky section 2: tau=10.1ms (fecha)
//      k = 2.384186e-06 (+2^-19 +2^-21)   G = +0.267446307   <-- G IMPOSED: total DC gain = 0
localparam integer EX_L2 = 23;
localparam signed [W_COEF+1:0] K_L2 = 2560;
localparam signed [W_COEF+1:0] G_L2 = 287168285;
localparam integer WS_L2 = BITS_IN + EX_L2 + 4;
localparam integer WP_L2 = WS_L2 + W_COEF + 2;
reg  signed [WS_L2-1:0] acc_L2 = 0;
// G_L2 = GH_L2 + GL_L2, half of its CSD terms each (pipeline stage 0)
localparam signed [W_COEF+1:0] GH_L2 = 287170560;
localparam signed [W_COEF+1:0] GL_L2 = -2275;
wire signed [WP_L2-1:0] ph_L2 = GH_L2 * (xs <<< EX_L2);
wire signed [WP_L2-1:0] pl_L2 = GL_L2 * (xs <<< EX_L2);
reg  signed [WP_L2-1:0] ph_L2_r = 0, pl_L2_r = 0;
always @(posedge clock or posedge rst)
	if (rst) begin ph_L2_r <= 0; pl_L2_r <= 0; end
	else     begin ph_L2_r <= ph_L2; pl_L2_r <= pl_L2; end
wire signed [WP_L2-1:0] tgt_L2 = (ph_L2_r + pl_L2_r + HALF) >>> W_COEF;
reg  signed [WP_L2-1:0] tgt_L2_r = 0;   // pipeline stage 1
always @(posedge clock or posedge rst)
	if (rst) tgt_L2_r <= 0; else tgt_L2_r <= tgt_L2;
wire signed [WP_L2-1:0] inc_L2 = (K_L2 * (tgt_L2_r - acc_L2) + HALF) >>> W_COEF;
always @(posedge clock or posedge rst)
	if (rst) acc_L2 <= 0; else acc_L2 <= acc_L2 + inc_L2;
wire signed [BITS_IN+16:0] out_L2 =
	(acc_L2 + (1 <<< (EX_L2-G_OUT_LOG-1))) >>> (EX_L2-G_OUT_LOG);

// ---- coupled (Gold-Rader) section 0: tau=1052.7us (par)
//      c = 1-Re(z) = 2.288818e-05   s = Im(z) = 4.917383e-07
localparam integer EX_A0 = 20;
localparam signed [W_COEF+1:0] C_A0 = 24576;
localparam signed [W_COEF+1:0] S_A0 = 528;
localparam signed [W_COEF+1:0] RA_A0 = 1280;
localparam signed [W_COEF+1:0] RB_A0 = -40;
localparam integer WS_A0 = BITS_IN + EX_A0 + 4;
localparam integer WP_A0 = WS_A0 + W_COEF + 2;
reg  signed [WS_A0-1:0] u_A0 = 0, v_A0 = 0;
wire signed [WP_A0-1:0] xn_A0 = xs_r <<< EX_A0;
wire signed [WP_A0-1:0] fa_A0 = (RA_A0*xn_A0 + HALF) >>> W_COEF;
wire signed [WP_A0-1:0] fb_A0 = (RB_A0*xn_A0 + HALF) >>> W_COEF;
reg  signed [WP_A0-1:0] fa_A0_r = 0, fb_A0_r = 0;   // pipeline stage 1
always @(posedge clock or posedge rst)
	if (rst) begin fa_A0_r <= 0; fb_A0_r <= 0; end
	else     begin fa_A0_r <= fa_A0; fb_A0_r <= fb_A0; end
// Feedback sum as a 2-level tree (2026-10-02): (u - C*u) + (fa - S*v).
// Same integer result as the serial chain; shorter loop path.
wire signed [WP_A0-1:0] cu_A0 = (C_A0*u_A0 + HALF) >>> W_COEF;
wire signed [WP_A0-1:0] cv_A0 = (C_A0*v_A0 + HALF) >>> W_COEF;
wire signed [WP_A0-1:0] su_A0 = (S_A0*u_A0 + HALF) >>> W_COEF;
wire signed [WP_A0-1:0] sv_A0 = (S_A0*v_A0 + HALF) >>> W_COEF;
wire signed [WP_A0-1:0] un_A0 = (u_A0 - cu_A0) + (fa_A0_r - sv_A0);
wire signed [WP_A0-1:0] vn_A0 = (v_A0 - cv_A0) + (fb_A0_r + su_A0);
always @(posedge clock or posedge rst) begin
	if (rst) begin u_A0 <= 0; v_A0 <= 0; end
	else     begin u_A0 <= un_A0; v_A0 <= vn_A0; end
end
wire signed [BITS_IN+16:0] out_A0 =
	((u_A0 <<< 1) + (1 <<< (EX_A0-G_OUT_LOG-1))) >>> (EX_A0-G_OUT_LOG);

// ---- coupled (Gold-Rader) section 1: tau=21.3us (par)
//      c = 1-Re(z) = 1.220703e-03   s = Im(z) = 1.708984e-03
localparam integer EX_A1 = 14;
localparam signed [W_COEF+1:0] C_A1 = 1310720;
localparam signed [W_COEF+1:0] S_A1 = 1835008;
localparam signed [W_COEF+1:0] RA_A1 = 57344;
localparam signed [W_COEF+1:0] RB_A1 = 49152;
localparam integer WS_A1 = BITS_IN + EX_A1 + 4;
localparam integer WP_A1 = WS_A1 + W_COEF + 2;
reg  signed [WS_A1-1:0] u_A1 = 0, v_A1 = 0;
wire signed [WP_A1-1:0] xn_A1 = xs_r <<< EX_A1;
wire signed [WP_A1-1:0] fa_A1 = (RA_A1*xn_A1 + HALF) >>> W_COEF;
wire signed [WP_A1-1:0] fb_A1 = (RB_A1*xn_A1 + HALF) >>> W_COEF;
reg  signed [WP_A1-1:0] fa_A1_r = 0, fb_A1_r = 0;   // pipeline stage 1
always @(posedge clock or posedge rst)
	if (rst) begin fa_A1_r <= 0; fb_A1_r <= 0; end
	else     begin fa_A1_r <= fa_A1; fb_A1_r <= fb_A1; end
// Feedback sum as a 2-level tree (2026-10-02): (u - C*u) + (fa - S*v).
// Same integer result as the serial chain; shorter loop path.
wire signed [WP_A1-1:0] cu_A1 = (C_A1*u_A1 + HALF) >>> W_COEF;
wire signed [WP_A1-1:0] cv_A1 = (C_A1*v_A1 + HALF) >>> W_COEF;
wire signed [WP_A1-1:0] su_A1 = (S_A1*u_A1 + HALF) >>> W_COEF;
wire signed [WP_A1-1:0] sv_A1 = (S_A1*v_A1 + HALF) >>> W_COEF;
wire signed [WP_A1-1:0] un_A1 = (u_A1 - cu_A1) + (fa_A1_r - sv_A1);
wire signed [WP_A1-1:0] vn_A1 = (v_A1 - cv_A1) + (fb_A1_r + su_A1);
always @(posedge clock or posedge rst) begin
	if (rst) begin u_A1 <= 0; v_A1 <= 0; end
	else     begin u_A1 <= un_A1; v_A1 <= vn_A1; end
end
wire signed [BITS_IN+16:0] out_A1 =
	((u_A1 <<< 1) + (1 <<< (EX_A1-G_OUT_LOG-1))) >>> (EX_A1-G_OUT_LOG);

// ------------------------------------------------------------- output ----
// PIPELINE STAGE 2 (2026-07-21, to close timing at 40 MHz): register every component
// output before the final sum. Without this the path 'FIR DSP cascade ->
// output sum -> clip' is combinational end to end and closes at 26.45 MHz
// in the full HITS build (slack -12.8 ns at 40 MHz): the Quartus maps the
// 13-tap FIR sum onto a SERIAL chain of DSP MACs (~21 ns) and the adder
// chain to the clip adds ~16 ns more. Registering the components splits it.
// Every term is delayed by exactly one sample, so the SHAPE IS UNCHANGED:
// out_new[n] = out_old[n-1]: +1 sample (3 -> 4; stage 1 above made it 5).
// Anything aligned downstream shifts with it: golden VCDs, and the anchor
// alignment of the baseline estimator (EST_LATENCY, EST_IA_INIT).
reg signed [BITS_IN+16:0] fir_out_r, out_L0_r, out_L1_r, out_L2_r, out_A0_r, out_A1_r;
always @(posedge clock or posedge rst) begin
	if (rst) begin
		fir_out_r <= 0;
		out_L0_r <= 0;
		out_L1_r <= 0;
		out_L2_r <= 0;
		out_A0_r <= 0;
		out_A1_r <= 0;
	end else begin
		fir_out_r <= fir_out;
		out_L0_r <= out_L0;
		out_L1_r <= out_L1;
		out_L2_r <= out_L2;
		out_A0_r <= out_A0;
		out_A1_r <= out_A1;
	end
end

// PIPELINE STAGE 3 (2026-10-01): the final sum is registered too, so the
// path 'components -> sum -> noise -> ADC clip' is split. +1 sample:
// Shape unchanged, as for the other stages (total latency: see stage 0).
wire signed [BITS_IN+16:0] total = fir_out_r
	+ out_L0_r
	+ out_L1_r
	+ out_L2_r
	+ out_A0_r
	+ out_A1_r;
reg  signed [BITS_IN+16:0] out_r = 0;
always @(posedge clock or posedge rst)
	if (rst) out_r <= 0; else out_r <= total;
assign out = out_r;

endmodule
