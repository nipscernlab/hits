// One DSP block of the Agilex 5 (tennm_mac) in the mode of one product
// of 27 x 27 (m27x27): x (the weight, 18 bits) times y (d, 20 bits), both sign-extended to 27 bits (the simulation model reads 27),
// with the input register of y, the two pipeline and the output registers, and the chain adder when CADEIA = 1 (resulta = x y +
// chainin). x has no input register here: it comes registered from the memory of the weights (MLAB with registered output; with
// the read going straight into the input register of the DSP, Quartus 26.3 left the memory in logic, ~2 600 ALMs a filter). The
// product reaches resulta 4 cycles after y, with x given one cycle after y. In Quartus it is the primitive. In simulation, with
// GAMMA_MAC_MODEL defined, it is the behavioural model below, the same arithmetic and the same registers, checked bit for bit against
// the simulation model of the primitive that comes with Quartus Pro (README.md of the project).
// clr, ena and accumulate are connected: Quartus refuses a DSP whose registers are used with those ports open.
module gamma_mac27 #(
    parameter CADEIA = 0
) (
    input                clk,
    input  signed [17:0] x,
    input  signed [19:0] y,
    input         [63:0] chainin,
    output        [63:0] chainout,
    output        [63:0] resulta
);
`ifdef GAMMA_MAC_MODEL
    // the behavioural model: y into its input register; x and that register into the input pipeline register (x has no input
    // register, so it is given one cycle after y); the product into the second pipeline register; the product plus the chain into the
    // output register, which is also the chain out. Every register starts at zero, as in the model of the primitive.
    reg  signed [26:0] y_e = 27'sd0, x_p = 27'sd0, y_p = 27'sd0;
    reg  signed [53:0] p_s = 54'sd0;
    reg         [63:0] r_o = 64'd0;
    wire signed [26:0] x27 = {{9{x[17]}}, x};
    wire signed [26:0] y27 = {{7{y[19]}}, y};
    always @(posedge clk) begin
        y_e <= y27;
        x_p <= x27;
        y_p <= y_e;
        p_s <= x_p * y_p;
        r_o <= {{10{p_s[53]}}, p_s} + (CADEIA ? chainin : 64'd0);
    end
    assign resulta  = r_o;
    assign chainout = r_o;
`else
    tennm_mac #(
        .ax_width(27), .ay_scan_in_width(27), .az_width(0), .bx_width(0), .by_width(0), .bz_width(0),
        .chain_inout_width(64), .result_a_width(64), .result_b_width(0), .scan_out_width(0),
        .operation_mode("m27x27"), .use_chainadder(CADEIA ? "true" : "false"),
        .ax_clken("no_reg"), .ay_scan_in_clken("0"), .input_pipeline_clken("0"), .second_pipeline_clken("0"), .output_clken("0"),
        .signed_max("true"), .signed_may("true")
    ) mac (.clk(clk), .clr(2'b00), .ena(3'b001), .accumulate(1'b0), .ax({{9{x[17]}}, x}), .ay({{7{y[19]}}, y}), .chainin(chainin), .chainout(chainout), .resulta(resulta));
`endif
endmodule
