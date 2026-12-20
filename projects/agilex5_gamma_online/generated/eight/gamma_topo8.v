// The gamma online filter: gamma_sistema8 between registers, only to measure resources and timing in Quartus (written by
// tools/gamma_hdl.py).
module gamma_topo8 (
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
    gamma_sistema8 s (.clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(xr), .d(), .d_slot(), .d_valido(), .ya(wa), .yb(wb),
                    .y_slot(), .y_valido(), .canal(), .aceito_0(), .aceito_2(), .aceito_3(), .sout(), .sout_en());
endmodule
