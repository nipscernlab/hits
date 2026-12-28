`timescale 1ns/100ps

// CSA + CR-4RC shaper: the generic "paper simulator" pulse.
//
// GENERATED from the transfer function of the chain below. Do not edit the
// coefficients by hand: rerun the generator instead
// (docs/develop/generated-files.md).
//
// The characteristic pulse is the EXACT readout chain of the group's papers
// (Electronics 14:493 signal generator): bi-exponential input (1/5 ns), CSA
// with a 51 ns feedback pole, and an unbuffered CR-4RC ladder with a 500 us
// CR and four 5 ns RC stages. Pulse: peak at 60.1 ns (on sample 2, sampling
// phase 10.10 ns), FWHM 114 ns, zero DC gain in continuous time, -2.5e-4
// tail out to ~0.5 ms.
//
// Structure: a 4-tap FIR head absorbs the 5 fast poles (their z-poles die
// within 2 samples; this includes the near-equal pair whose +-3.06e4 partial
// -fraction residues would cancel catastrophically in raw parallel fixed
// point) + 3 first-order direct-form IIR sections (tau = 500 us, 51 ns,
// 41.5 ns). Every arithmetic shift rounds to nearest (adds half an LSB
// first). Shape error of the integer model vs the exact kernel: 1e-7 of the
// peak (impulse 4095); 2.6e-6 for a small impulse (190).
//
// NOTE the kernel's SAMPLE SUM is -0.02466, not zero: the continuous pulse
// has exactly zero DC gain, but it is fast (5 ns edges), so summing samples
// at 25 ns aliases the 40 MHz harmonics (Poisson summation). The steady
// baseline is therefore -0.02466 * mean(input): that is the baseline-shift
// physics of the sampled chain that the papers describe, not a fixed-point
// artifact, and it is NOT removed here.
//
// Latency: 5 cycles with PIPE_IN = 1 (the default). Since 2026-10-03 the input
// was registered (latency 2); since 2026-10-14 everything outside the three
// section loops is pipelined too (R_k*x, the FIR products and sum, the final
// sum and rounding), the same values 3 cycles later: on the Cyclone V the
// simulator with this shaper goes 53.7 -> 79.2 MHz (worst corner), and the
// limit is now the section loop itself (Q_k*y_k in DSP blocks plus one add;
// an exact CSD shift-add tree of Q_k was slower, 76.8 MHz, and larger).
// PIPE_IN = 0 keeps the original single-cycle datapath, latency 1 (the paper
// build, macro USE_SHAPER_NO_PIPE). The shape is the same, only delayed.
//
// WARNING: the constants below bake in G_OUT_LOG = 10 (output scale 2**10,
// the HITS convention shared by the other shapers). The parameter exists for
// interface compatibility only.
module shaper_csa_cr4rc
#(
	parameter BITS_IN = 34,
	parameter G_OUT_LOG = 10,
	parameter PIPE_IN = 1
)
(
	input  clock, rst,
	input  signed [BITS_IN-1:0] in,
	output signed [BITS_IN+16:0] out
);

localparam integer SC = 30;      // fraction bits of the feedback coefficients
localparam integer F  = 20;       // fraction bits of the section states
localparam integer BC = 18;      // fraction bits of the FIR taps
localparam integer WY = BITS_IN + 40;             // section state width
localparam integer WS = WY + 2;                   // final adder width

// Constants are SIZED literals on purpose: an unsized decimal literal is
// 32 bits in Verilog, which silently truncates R1/R2 (34 bits) -- found on
// Vivado (2026-09-01).
// feedback coefficients q_k * 2**SC (tau = 500 us, 51 ns, 41.5 ns)
localparam signed [SC+1:0] Q0 =  32'sd1073688140;
localparam signed [SC+1:0] Q1 =  32'sd657673614;
localparam signed [SC+1:0] Q2 =  32'sd587460796;
// input gains r_k * 2**(G_OUT_LOG+F)
localparam signed [35:0] R0 = -36'sd273473;
localparam signed [35:0] R1 =  36'sd15294322478;
localparam signed [35:0] R2 = -36'sd15580950631;
// FIR taps c_m * 2**(G_OUT_LOG+BC) (the 5 fast poles, collapsed)
localparam signed [27:0] T0 =  28'sd92737730;
localparam signed [27:0] T1 =  28'sd1545777;
localparam signed [27:0] T2 =  28'sd16631;
localparam signed [27:0] T3 =  28'sd154;

localparam signed [SC:0] HALF_SC = 1 <<< (SC - 1);
localparam signed [F:0]  HALF_F  = 1 <<< (F - 1);

reg signed [BITS_IN-1:0] x1 = 0, x2 = 0, x3 = 0;   // FIR delay line
reg signed [WY-1:0] y0 = 0, y1 = 0, y2 = 0;        // IIR section states
reg signed [BITS_IN+16:0] acc = 0;                 // registered, rounded output

generate
if (PIPE_IN == 0) begin : comb
	// the original single-cycle datapath (the paper build): latency 1
	wire signed [BITS_IN-1:0] x0 = in;
	wire signed [BC+BITS_IN+12:0] fir =
		T0 * x0 + T1 * x1 + T2 * x2 + T3 * x3;
	wire signed [SC+WY+1:0] p0 = Q0 * y0, p1 = Q1 * y1, p2 = Q2 * y2;
	wire signed [WY-1:0] y0n = R0 * x0 + ((p0 + HALF_SC) >>> SC);
	wire signed [WY-1:0] y1n = R1 * x0 + ((p1 + HALF_SC) >>> SC);
	wire signed [WY-1:0] y2n = R2 * x0 + ((p2 + HALF_SC) >>> SC);
	wire signed [WS-1:0] total = y0n + y1n + y2n + ((fir <<< (F - BC)));
	always @(posedge clock or posedge rst)
		if (rst) begin
			x1 <= 0; x2 <= 0; x3 <= 0; y0 <= 0; y1 <= 0; y2 <= 0; acc <= 0;
		end else begin
			x1 <= x0; x2 <= x1; x3 <= x2;
			y0 <= y0n; y1 <= y1n; y2 <= y2n;
			acc <= (total + HALF_F) >>> F;
		end
end else begin : pipe
	// pipelined datapath, the same values 3 cycles later than before (latency 5):
	//   e1  x0 <= in;  e2  m_k <= R_k*x0, FIR products;  e3  y_k loop, FIR sum;
	//   e4  partial sums;  e5  acc.
	// The section loop keeps only Q_k*y_k + A_k: since R_k*x is an integer,
	//   R*x + ((Q*y + 2^(SC-1)) >>> SC) == (Q*y + R*x*2^SC + 2^(SC-1)) >>> SC,
	// and A_k = {m_k, 1, (SC-1) zeros} is that sum by concatenation, no adder.
	reg signed [BITS_IN-1:0] x0 = 0;
	reg signed [BITS_IN+35:0] m0 = 0, m1 = 0, m2 = 0;
	reg signed [BC+BITS_IN+12:0] f0 = 0, f1 = 0, f2 = 0, f3 = 0, fir = 0;
	reg signed [WS-1:0] s01 = 0, s2f = 0;
	wire signed [SC+WY+1:0] a0 = $signed({m0, 1'b1, {(SC-1){1'b0}}});
	wire signed [SC+WY+1:0] a1 = $signed({m1, 1'b1, {(SC-1){1'b0}}});
	wire signed [SC+WY+1:0] a2 = $signed({m2, 1'b1, {(SC-1){1'b0}}});
	wire signed [SC+WY+1:0] n0 = Q0 * y0 + a0, n1 = Q1 * y1 + a1, n2 = Q2 * y2 + a2;
	always @(posedge clock or posedge rst)
		if (rst) begin
			x0 <= 0; x1 <= 0; x2 <= 0; x3 <= 0;
			m0 <= 0; m1 <= 0; m2 <= 0;
			f0 <= 0; f1 <= 0; f2 <= 0; f3 <= 0; fir <= 0;
			y0 <= 0; y1 <= 0; y2 <= 0;
			s01 <= 0; s2f <= 0; acc <= 0;
		end else begin
			x0 <= in; x1 <= x0; x2 <= x1; x3 <= x2;
			m0 <= R0 * x0; m1 <= R1 * x0; m2 <= R2 * x0;
			f0 <= T0 * x0; f1 <= T1 * x1; f2 <= T2 * x2; f3 <= T3 * x3;
			fir <= (f0 + f1) + (f2 + f3);
			y0 <= n0 >>> SC; y1 <= n1 >>> SC; y2 <= n2 >>> SC;
			s01 <= y0 + y1;
			s2f <= y2 + (fir <<< (F - BC)) + HALF_F;
			acc <= (s01 + s2f) >>> F;
		end
end
endgenerate

assign out = acc;

endmodule
