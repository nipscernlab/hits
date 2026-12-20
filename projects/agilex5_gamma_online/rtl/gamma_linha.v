// One channel: the delay line, common to the two filters. Tap 0 is d of this cycle (not registered: the
// filter ends inside the BC in which the sample arrives), tap j the d of j BCs before.
module gamma_linha #(
    parameter M  = 5,
    parameter WD = 20
) (
    input                  clk,
    input                  rst,
    input  signed [WD-1:0] d,
    output     [M*WD-1:0]  taps
);
    reg [(M-1)*WD-1:0] r;
    assign taps = {r, d};
    always @(posedge clk) begin
        if (rst) r <= 0;
        else     r <= taps[(M-1)*WD-1:0];
    end
endmodule
