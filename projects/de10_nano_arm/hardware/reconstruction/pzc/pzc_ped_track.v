`timescale 1ns/100ps

// Pole-zero cancellation (PZC) with pedestal tracking.
//
// Restores the baseline of the AC-coupled shaper output: cancels the AC pole
// (time constant = M_FACTOR clock periods) with an integrator, applies gated
// corrections to the accumulator during long gaps of the bunch train (detected
// when the mask stays low for BT_NUM samples), and tracks the pedestal from
// those corrections.
//
// M_FACTOR = 1935 puts the zero on the dominant slow pole of the FENICS shaper
// (48.4 us = 1936 periods of 25 ns, 89 % of the slow area of the 14-pole fit in
// shaper_fenics.v). The accumulator correction averages every gap sample, of
// either sign. There is no divergence reset (issue #50).
//
// Pedestal (issue #52, 2026-12-13): the register has PED_FRAC fraction bits.
// An error d in it adds d*(M+1) to io_out at every sample, so the mean m of
// the K_CORR gap samples that an accumulator correction takes out is about
// d times the samples since the previous correction; the register moves by
// m / 2^(clog2(M+1) + PED_GAIN_SHIFT), rounded to 2^-PED_FRAC, at each
// correction: a shift, no divider. With M = 1935 that is m/(M+1) times
// g = 1936/8192 = 0.236 (the floating-point model used g = 1/4; 1/8 to 1/2 work).
// Until 2026-12-13 the register moved by +-1 ADC when io_out drifted by more
// than 65 over 13 gap samples, a threshold that the noise alone crossed (65 is
// 1/30 ADC at the input with M = 1935), so it wandered +-3 ADC around the mean.
// The arithmetic runs on 2^-PED_FRAC ADC; io_out is rounded back to the integer
// scale of before (gain M+1), and the pedestal port is the register rounded.
module pzc_ped_track
#(
	parameter NBITS_IN  = 12,          // input data width
	parameter NBITS_OUT = 28,          // output data width
	parameter M_FACTOR  = 1935,        // PZC M factor (AC pole, in clock periods)
	parameter K_CORR = 2**4,           // gap samples averaged by an accumulator correction
	parameter BT_NUM = 16,             // low-mask samples that define a long gap
	parameter PED_FRAC = 4,            // fraction bits of the pedestal register
	parameter PED_GAIN_SHIFT = 2       // the pedestal moves by m / 2^(clog2(M+1) + PED_GAIN_SHIFT)
)
(
	input                             clk, rst,
	input                             bt_mask_out,   // bunch-train mask (0 = gap)
	input   signed    [NBITS_IN -1:0] in,
	output signed     [NBITS_IN -1:0] pedestal,
	output signed     [NBITS_OUT-1:0] io_out
);

localparam integer F  = PED_FRAC;
localparam integer WS = NBITS_OUT + F;              // io_out and the accumulator on 2^-F
localparam integer WP = NBITS_IN + F + 1;           // the pedestal register
localparam integer SH = $clog2(M_FACTOR + 1) + PED_GAIN_SHIFT;   // the step of the pedestal: m >>> SH

reg signed [WP-1:0] ped_q = 0;                      // pedestal, 2^-F ADC
reg signed [WS-1:0] out_delay = 0;                  // accumulator, 2^-F
reg signed [WS-1:0] m_out = 0;                      // accumulator correction, 2^-F
reg signed [WS+$clog2(K_CORR):0] sum = 0;           // sum of gap samples
reg [20:0] cont1 = 0;                               // gap-sample counter of the correction
reg [20:0] cont_bt = 0;                             // samples with the mask low

wire signed [WP-1:0] x_q  = ($signed(in) <<< F) - ped_q;           // (in - pedestal), 2^-F
wire signed [WS-1:0] io_q = x_q + out_delay + M_FACTOR * x_q;      // PZC output, 2^-F
wire signed [WS-1:0] m_new = sum >>> $clog2(K_CORR);               // mean of the gap samples
wire signed [WS-1:0] dped  = (m_new + (1 <<< (SH - 1))) >>> SH;   // the step, 2^-F, rounded

always @(posedge clk or posedge rst)
begin
	if (rst) begin
		ped_q <= 0;
		out_delay <= 0;
		m_out <= 0;
		sum <= 0;
		cont1 <= 0;
		cont_bt <= 0;
	end
	else begin
		out_delay <= x_q + out_delay - m_out;

		if (bt_mask_out == 0)               // inside a gap
			cont_bt <= cont_bt + 1'd1;
		else
			cont_bt <= 0;

		if (cont_bt >= BT_NUM) begin        // long gap: the correction is active
			if (cont1 == K_CORR) begin              // K_CORR gap samples:
				m_out <= m_new;                     // correct the accumulator by their mean
				ped_q <= ped_q + dped[WP-1:0];      // and move the pedestal by m >>> SH
				cont1 <= 0;
				sum <= 0;
			end
			else begin
				m_out <= 0;
				cont1 <= cont1 + 1'd1;
				sum <= sum + io_q;
			end
		end
		else begin                          // outside a long gap: idle state
			cont1 <= 0;
			sum <= 0;
			m_out <= 0;
		end
	end
end

assign io_out   = (io_q + (1 <<< (F - 1))) >>> F;                  // back to gain M+1, rounded
assign pedestal = (ped_q + (1 <<< (F - 1))) >>> F;

endmodule
