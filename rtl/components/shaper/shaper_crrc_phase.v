`timescale 1ns/100ps

// shaper_crrc_phase.v -- the CR-RC^n shaper with a PHASE per hit.
//
// The datapath of shaper_crrc.v (read its header first), plus the phase of each
// hit: phase k <-> phi = (k - 32) * 25/64 ns, phi > 0 = the hit arrives later, the
// convention of the other *_phase shapers. Phase 32 gives the output of
// shaper_crrc bit for bit.
//
// A hit of phase phi is an impulse at k*Ts + phi. The stage voltages it leaves
// are exact, as in the base shaper (impulse invariance):
//   phi <= 0: it enters on sample k as Phi(d) e0, d = -phi
//   phi >  0: it enters on sample k+1 as Phi(d) e0, d = Ts - phi
// with Phi(d) e0 = (b_0 .. b_N), b_j = e^-a a^j / j!, a = d / tau: N+1 products
// of the hit, all coefficients in [0, 1]. The output is advanced by phi0 =
// N tau mod Ts (the sample on the peak), so the sample before the one where the
// hit enters may already have pulse: pre = h(phi0 + d - Ts), at most one sample,
// one more product added to that output sample directly.
//
// The 64 words {late, pre, b_N .. b_0} are computed at elaboration (constant
// functions, 27-bit coefficients with 26 fraction bits) into a ROM read by the
// phase of the hit. The ROM is not writable: the shape is fixed by N and tau, and
// the phase index comes from the core (32 + PHASE0, plus the jitter). A fixed
// phase set by the bus is therefore the register PHASE0, not a loaded word.
//
// Error against the exact convolution with h(t - phi), integer model, random hits
// and random phases (2026-11-29): the same as the base shaper, below 3.2e-3 ADC
// counts up to tau = 25 ns, 4.4e-3 with N = 10 and tau = 200 ns.
//
// Cost on top of shaper_crrc: N+2 products of the hit (27 bits by BITS_IN), N+2
// registers of the late hits, one adder more per stage and on the output, and a
// ROM of 64 words of 27(N+2)+1 bits. Latency 5, as the base shaper.

module shaper_crrc_phase
#(
	parameter BITS_IN = 34,
	parameter G_OUT_LOG = 10,
	parameter integer N = 4,          // order: CR-RC^N
	parameter integer TAU_PS = 10000  // tau of each stage, in ps
)
(
	input  clock, rst,
	input  signed [BITS_IN-1:0] in,
	input  [5:0] phase,               // phase of the hit of this cycle, 0..63 (32 = none)
	output signed [BITS_IN+16:0] out
);

localparam integer TS = 25000;      // sampling period, ps
localparam integer QB = 64;         // fraction bits of the constants at elaboration
localparam integer MB = 26;         // magnitude bits of a mantissa (27-bit signed)
localparam integer WM = MB + 1;     // mantissa width
localparam integer G0 = 8;          // guard bits of the sums, below the state LSB
localparam integer SHMAX = 60;      // largest shift of a mantissa (tiny coefficients)

generate
if (N < 1 || N > 10) begin : erro_n
	ERROR_shaper_crrc_phase_N_must_be_in_1_to_10 e ();
end
if (TAU_PS < 1000 || TAU_PS > 200000) begin : erro_tau
	ERROR_shaper_crrc_phase_TAU_PS_must_be_in_1000_to_200000 e ();
end
endgenerate

// ---------------------------------------------------------------- constants ---
// smallest b with 2^b * den >= num
function integer clog2_ratio;
	input integer num, den;
	integer b;
	begin
		clog2_ratio = 0;
		for (b = 30; b >= 0; b = b - 1)
			if (({32'd0, den[31:0]} << b) >= num) clog2_ratio = b;
	end
endfunction

localparam integer LT  = clog2_ratio(TS + TAU_PS, TS);       // ceil(log2(1 + tau/Ts))
localparam integer LNT = clog2_ratio(TS + N * TAU_PS, TS);   // ceil(log2(1 + N tau/Ts))
localparam integer F   = 8 + LNT + LT;                       // fraction bits of the state
localparam integer WY  = BITS_IN + LT + 1 + F;               // state width
localparam integer WP  = WM + WY;                            // product width
localparam integer WA  = WY + G0 + 5;                        // sum width
localparam integer SH  = F + G0 - G_OUT_LOG;                 // output shift

// e^(-num/den), num/den in [0, 30], scaled by 2^64 (200-bit integers, elaboration only)
function [199:0] exp_neg_q64;
	input integer num, den;
	reg [199:0] x, s, t;
	integer i, k;
	begin
		x = ({168'd0, num[31:0]} << QB) / den;
		k = 0;
		for (i = 0; i < 8; i = i + 1)            // halve x below 1/4
			if (x > (200'd1 << (QB - 2))) begin
				x = x >> 1;
				k = k + 1;
			end
		// e^-x = 1 - x + x^2/2 - ...: the terms alternate and fall, 0 <= partial sums <= 1
		s = 200'd1 << QB;
		t = 200'd1 << QB;
		for (i = 1; i <= 24; i = i + 1) begin
			t = ((t * x) >> QB) / i;
			if (i % 2) s = s - t;
			else       s = s + t;
		end
		for (i = 0; i < 8; i = i + 1)
			if (i < k) s = (s * s + (200'd1 << (QB - 1))) >> QB;
		exp_neg_q64 = s;
	end
endfunction

// loop coefficient Phi_m = e^-r r^m / m!, r = TS/TAU, scaled by 2^64
function [199:0] phi_q64;
	input integer m;
	integer i;
	begin
		phi_q64 = exp_neg_q64(TS, TAU_PS);
		for (i = 1; i <= m; i = i + 1)
			phi_q64 = (phi_q64 * TS) / (TAU_PS * i);
	end
endfunction

// output coefficient c_m = g e^-rho rho^m / m!, rho = PHI/TAU, scaled by 2^64
localparam integer PHI = (N * TAU_PS) % TS;
function [199:0] out_q64;
	input integer m;
	integer i;
	begin
		out_q64 = (200'd1 << (2 * QB)) / exp_neg_q64(N, 1);          // e^N
		for (i = 1; i <= N; i = i + 1)
			out_q64 = (out_q64 * i) / N;                              // g = N! e^N / N^N
		out_q64 = (out_q64 * exp_neg_q64(PHI, TAU_PS)) >> QB;         // g e^-rho
		for (i = 1; i <= m; i = i + 1)
			out_q64 = (out_q64 * PHI) / (TAU_PS * i);
	end
endfunction

// v (scaled by 2^64, below 2^70) -> {one, sh[7:0], m[WM-1:0]}, v ~ one + m 2^-sh,
// m normalized to MB bits (rounded), sh <= SHMAX
function [WM+8:0] quant;
	input [199:0] v;
	reg one, neg;
	reg [199:0] a, mm;
	integer p, i, sh;
	begin
		one = (v >= (200'd1 << (QB - 1)));
		if (one) begin
			neg = (v < (200'd1 << QB));
			a = neg ? (200'd1 << QB) - v : v - (200'd1 << QB);
		end else begin
			neg = 0;
			a = v;
		end
		p = -1;                                   // the leading bit of |v - one|
		for (i = 0; i < 80; i = i + 1)
			if (a[i]) p = i;
		if (p < 0) begin
			quant = {one, 8'd0, {WM{1'b0}}};
		end else begin
			sh = MB - 1 + QB - p;                 // m in [2^(MB-1), 2^MB)
			if (sh > SHMAX) sh = SHMAX;
			mm = (a + (200'd1 << (QB - sh - 1))) >> (QB - sh);
			if (mm == (200'd1 << MB)) begin       // rounded up to 2^MB: one bit less
				mm = mm >> 1;
				sh = sh - 1;
			end
			if (neg) mm = -mm;
			quant = {one, sh[7:0], mm[WM-1:0]};
		end
	end
endfunction

// ------------------------------------------------------- the phase table ---
localparam integer WB = 27;                    // a coefficient: 27 bits, unsigned
localparam integer FB = WB - 1;                // its fraction bits (1.0 = 2^26)
localparam integer WW = (N + 2) * WB + 1;      // a word: b_0 .. b_N, pre, late

// coefficient c of phase p, scaled by 2^64: b_c for c <= N, pre for c = N+1
function [199:0] ph_q64;
	input integer p, c;
	integer d64, pre64, i;
	reg [199:0] v, x, xn;
	begin
		d64 = ((p > 32) ? 96 - p : 32 - p) * TS;     // d = d64 / 64 ps
		if (c <= N) begin
			v = exp_neg_q64(d64, 64 * TAU_PS);
			for (i = 1; i <= c; i = i + 1)
				v = (v * d64) / (64 * TAU_PS * i);
		end else begin
			pre64 = 64 * PHI + d64 - 64 * TS;        // h(phi0 + d - Ts), 0 before the pulse
			if (pre64 > 0) begin
				x = ({168'd0, pre64[31:0]} << QB) / (64 * N * TAU_PS);
				xn = 200'd1 << QB;
				for (i = 1; i <= N; i = i + 1)
					xn = (xn * x) >> QB;
				v = (xn * ((200'd1 << (2 * QB)) / exp_neg_q64(N, 1))) >> QB;   // x^N e^N
				v = (v * exp_neg_q64(pre64, 64 * TAU_PS)) >> QB;               // e^-N x
			end else
				v = 0;
		end
		ph_q64 = v;
	end
endfunction

// the word of phase p: {late, pre, b_N, .., b_0}, each rounded to FB fraction bits
function [WW-1:0] ph_word;
	input integer p;
	integer c;
	reg [199:0] q;
	begin
		ph_word = 0;
		for (c = 0; c <= N + 1; c = c + 1) begin
			q = (ph_q64(p, c) + (200'd1 << (QB - FB - 1))) >> (QB - FB);
			ph_word[c*WB +: WB] = q[WB-1:0];
		end
		ph_word[WW-1] = (p > 32);
	end
endfunction

(* romstyle = "M10K" *) reg [WW-1:0] rom_ph [0:63];
integer ip;
initial
	for (ip = 0; ip < 64; ip = ip + 1)
		rom_ph[ip] = ph_word(ip);

// ---------------------------------------------------------------- datapath ---
// e1 x0 and the word of its phase (the ROM); e2 the products of the hit, each on
// its grid, and what enters now: the hit of phase <= 0 plus the one of phase > 0
// kept from the cycle before; e3 the stage loop (t[k]); e4 the output products;
// e5 their sum, rounded (the base shaper sums in e4 and rounds in e5: the same
// values, the same latency). The states and the products are flat vectors
// written by one always block: one driver per register.
reg signed [BITS_IN-1:0] x0 = 0;               // e1: the input
reg [WW-1:0] w_ph = 0;                         // e1: the word of its phase
reg [(N+1)*WY-1:0] inj = 0;                    // e2: what enters stage j now
reg [(N+1)*WY-1:0] ul = 0;                     // e2: the hit of phase > 0, for next cycle
reg signed [WA-1:0] injp = 0;                  // e2: the pre that enters the output now
reg signed [WA-1:0] ulp = 0;                   // e2: the pre of phase > 0, for next cycle
reg [(N+1)*WY-1:0] ts = 0;                     // e3: t[k], F fraction bits
reg [(N+1)*WA-1:0] ps = 0;                     // e4: c(l) t_l, G0 guard bits
reg signed [BITS_IN+16:0] acc = 0;             // e5

wire late = w_ph[WW-1];
wire [(N+1)*WY-1:0] ts_next;
wire [(N+1)*WY-1:0] un;                        // the hit times b_j, on the state grid
wire [(N+1)*WY-1:0] inj_next;
wire [(N+1)*WA-1:0] ps_next;
wire signed [WA-1:0] po_sum [0:N+1];           // running sum of the output products
localparam signed [WA-1:0] HALF_G0  = 1 <<< (G0 - 1);
localparam signed [WA-1:0] HALF_OUT = 1 <<< (SH - 1);

// x0 * coefficient (FB fraction bits) -> TO fraction bits, rounded to nearest
function signed [WA-1:0] align;
	input signed [BITS_IN+WB:0] prod;
	input integer to;
	reg signed [BITS_IN+WB+40:0] w;
	begin
		w = prod;
		if (to >= FB) align = w <<< (to - FB);
		else          align = (w + (1 <<< (FB - to - 1))) >>> (FB - to);
	end
endfunction

wire signed [BITS_IN+WB:0] pre_prod = x0 * $signed({1'b0, w_ph[(N+1)*WB +: WB]});
wire signed [WA-1:0] upn = align(pre_prod, F + G0);   // pre, on the output grid

genvar j, l;
generate
for (j = 0; j <= N; j = j + 1) begin : stage
	wire signed [WY-1:0] t = ts[j*WY +: WY];
	wire signed [WA-1:0] acc_l [0:j+1];        // running sum of Phi_(j-l) t_l
	assign acc_l[0] = HALF_G0;
	for (l = 0; l <= j; l = l + 1) begin : tap
		localparam [WM+8:0] QP = quant(phi_q64(j - l));
		localparam ONE = QP[WM+8];
		localparam integer SHL = QP[WM+7:WM] - G0;
		localparam signed [WM-1:0] M = QP[WM-1:0];
		wire signed [WY-1:0] tl = ts[l*WY +: WY];
		wire signed [WP-1:0] prod = M * tl;
		wire signed [WA-1:0] t_one = ONE ? ($signed(tl) <<< G0) : 0;
		wire signed [WA-1:0] t_m = (M == 0) ? 0 : (prod >>> SHL);
		assign acc_l[l+1] = acc_l[l] + t_one + t_m;
	end
	wire signed [WA-1:0] tn = acc_l[j+1] >>> G0;
	assign ts_next[j*WY +: WY] = tn[WY-1:0] + $signed(inj[j*WY +: WY]);
	// the hit of this phase: now (phi <= 0) or in the next cycle (phi > 0)
	wire signed [BITS_IN+WB:0] bprod = x0 * $signed({1'b0, w_ph[j*WB +: WB]});
	wire signed [WA-1:0] ub = align(bprod, F);
	assign un[j*WY +: WY] = ub[WY-1:0];
	wire signed [WY-1:0] u_now = late ? 0 : ub[WY-1:0];
	assign inj_next[j*WY +: WY] = u_now + $signed(ul[j*WY +: WY]);
	// output product c(j) t_j, aligned on 2^-(F+G0)
	localparam [WM+8:0] CP = quant(out_q64(N - j));
	localparam CONE = CP[WM+8];
	localparam integer CSH = CP[WM+7:WM] - G0;
	localparam signed [WM-1:0] CM = CP[WM-1:0];
	wire signed [WP-1:0] cprod = CM * t;
	wire signed [WA-1:0] c_one = CONE ? ($signed(t) <<< G0) : 0;
	wire signed [WA-1:0] c_m = (CM == 0) ? 0 : (cprod >>> CSH);
	if (j == 0) begin : pre0
		// the sample before the one where the hit enters: its pre
		assign ps_next[j*WA +: WA] = c_one + c_m + injp;
	end else begin : prej
		assign ps_next[j*WA +: WA] = c_one + c_m;
	end
	assign po_sum[j+1] = po_sum[j] + $signed(ps[j*WA +: WA]);
end
endgenerate
assign po_sum[0] = HALF_OUT;

always @(posedge clock)
	w_ph <= rom_ph[phase];

always @(posedge clock or posedge rst)
	if (rst) begin
		x0 <= 0; inj <= 0; ul <= 0; injp <= 0; ulp <= 0; ts <= 0; ps <= 0; acc <= 0;
	end else begin
		x0   <= in;
		inj  <= inj_next;
		ul   <= late ? un : 0;
		injp <= (late ? 0 : upn) + ulp;
		ulp  <= late ? upn : 0;
		ts   <= ts_next;
		ps   <= ps_next;
		acc  <= po_sum[N+1] >>> SH;
	end

assign out = acc;

endmodule
