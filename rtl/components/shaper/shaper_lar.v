`timescale 1ns/100ps

// LAr shaper: the physics pulse of one region of the ATLAS liquid-argon calorimeter,
// with a phase per hit (issue #46, 2026-12-01).
//
// The pulse is the RTM physics wave of one channel (Response Transformation Method,
// COOL /LAR/ElecCalibOfl/PhysWaves/RTM, tag LARElecCalibOflPhysWavesRTM-RUN2-UPD3-00,
// run 520451, high gain), measured every ~1 ns over ~800 ns. There is no H(s): the
// pulse is the wave itself, so the shaper is a 32-tap FIR at 25 ns. One channel per
// region, 15 regions (EMB PS..3, EMEC PS..3, HEC 0..3, FCal 1..3); the region is chosen
// at synthesis by its table, MEM_PH (lar/shaper_lar_<region>.mif, written by
// lar/make_lar.py, see lar/README.md).
//
// The table holds the 64 phases, phase k <-> phi = (k - 32)*25/64 ns, phi > 0 = the hit
// arrives later; one line per phase, 32 taps of WC bits, tap 0 in the low bits. A tap is
// the wave at t_peak + (k - P)*25 ns - phi, P = PEAK_SAMPLE, interpolated linearly from
// the measured wave, times 2**FB: phase 32 puts sample P on the peak, which is 1.
// The FIR is transposed, so every hit carries its own 32 taps: pulses of different
// phases overlap without mixing. The phase index comes from hits_core (32 + PHASE0, or
// the draw of the jitter), so the fixed phase changes at run time through the register
// PHASE0 and the jitter through SIGMA; the table is not loaded by the configuration bus
// (vectors 4 and 5 do not exist for this shaper).
//
// Datapath: e1 the input and the word of its phase (the ROM); e2 the 32 products; e3 the
// transposed chain s_k = s_(k+1) + x*c_k; e4 s_0 rounded to the output scale 2**G_OUT_LOG
// (the scale of the other shapers: a hit of energy E peaks at E * 2**10). Latency 4: a
// hit on the input at cycle n gives its sample 0 on the output at n + 4.
module shaper_lar
#(
	parameter BITS_IN = 13,
	parameter G_OUT_LOG = 10,
	parameter MEM_PH = "shaper_lar_EMB_2.mif",
	parameter integer NT = 32,          // taps (32 x 25 ns = 800 ns)
	parameter integer WC = 18,          // bits of a tap, signed
	parameter integer FB = 16           // fraction bits of a tap (the peak is 2**FB)
)
(
	input  clock, rst,
	input  signed [BITS_IN-1:0] in,
	input  [5:0] phase,
	output signed [BITS_IN+16:0] out
);

localparam integer WW = NT * WC;                 // bits of a table line
localparam integer WP = BITS_IN + WC;            // a product
localparam integer WA = BITS_IN + WC + 6;        // the chain (32 taps: 5 bits of growth)
localparam integer SH = FB - G_OUT_LOG;          // from the taps to the output scale
localparam signed [WA-1:0] HALF = 1 <<< (SH - 1);

(* romstyle = "M10K" *) reg [WW-1:0] rom_ph [0:63];
initial $readmemb(MEM_PH, rom_ph);

reg signed [BITS_IN-1:0] x1 = 0;                // e1
reg [WW-1:0] w_ph = 0;                          // e1: the taps of its phase
reg [NT*WP-1:0] m = 0;                          // e2: the products
reg [NT*WA-1:0] s = 0;                          // e3: the chain
reg signed [BITS_IN+16:0] acc = 0;              // e4

wire [NT*WP-1:0] m_next;
wire [NT*WA-1:0] s_next;

genvar k;
generate
for (k = 0; k < NT; k = k + 1) begin : tap
	wire signed [WC-1:0] c = w_ph[k*WC +: WC];
	wire signed [WP-1:0] p = x1 * c;
	assign m_next[k*WP +: WP] = p;
	wire signed [WA-1:0] up;
	if (k == NT - 1) begin : last
		assign up = 0;
	end else begin : mid
		assign up = s[(k+1)*WA +: WA];
	end
	assign s_next[k*WA +: WA] = up + $signed(m[k*WP +: WP]);
end
endgenerate

wire signed [WA-1:0] s0 = s[0 +: WA];
wire signed [WA-1:0] rounded = (s0 + HALF) >>> SH;

always @(posedge clock)
	w_ph <= rom_ph[phase];

always @(posedge clock or posedge rst)
	if (rst) begin
		x1 <= 0; m <= 0; s <= 0; acc <= 0;
	end else begin
		x1  <= in;
		m   <= m_next;
		s   <= s_next;
		acc <= rounded[BITS_IN+16:0];
	end

assign out = acc;

endmodule
