// The gamma online filter: gamma_sistema between registers, only to measure resources and timing in Quartus (written by
// tools/gamma_hdl.py). The sample and the two outputs are registered here, so the path of the filters (the memory of the
// means, the subtraction, the products, the sum and the rounding) is timed against the clock of the samples.
module gamma_topo (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [14:0] x,
    output reg signed [28:0] ya,
    output reg signed [29:0] yb
);
    reg [14:0] xr;
    wire signed [28:0] wa;
    wire signed [29:0] wb;
    always @(posedge clk) begin
        xr <= x;
        ya <= wa;
        yb <= wb;
    end
    gamma_sistema s (.clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(xr), .d(), .ya(wa), .yb(wb), .bcid(), .aceito_0(), .aceito_2(),
                   .sout(), .sout_en());
endmodule
