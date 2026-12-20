// One channel: the moving average per class of BCID, keeping the fraction in d.
// m <- m + (((x 2^FRAC) - m) + 2^(KSH-1)) >> KSH on every sample, per class; d = 16 x - m rounded to 1/16 ADC, with the mean BEFORE the
// update. The memory is read without a clock (MLAB) and d is combinational: nothing is added to the latency of the filters.
// SEMENTE = 1: in the first two orbits out of reset the sample itself is written (the start on the board).
// SEMENTE = 0: the memory starts from INIT (one word per class, hexadecimal, FRAC fraction bits: the simulation
// starts from the complete mean of each class, as the model).
module gamma_avrg_cl #(
    parameter WX      = 15,
    parameter FRAC    = 20,
    parameter KSH     = 16,
    parameter SEMENTE = 1,
    parameter NBC     = 3564,
    parameter INIT    = "gamma_media.hex"
) (
    input                    clk,
    input                    rst,
    input           [WX-1:0] x,
    input              [5:0] classe,
    output signed   [WX+4:0] d
);
    localparam WM = WX + FRAC + 1;
    reg signed [WM-1:0] mem [0:63];
    integer k;
    initial begin
        for (k = 0; k < 64; k = k + 1) mem[k] = 0;
        if (SEMENTE == 0) $readmemh(INIT, mem);
    end

    wire signed [WM-1:0] mm   = mem[classe];
    wire signed [WM-1:0] xv   = {1'b0, x, {FRAC{1'b0}}};
    wire signed [WM-1:0] um   = 1;
    wire signed [WM-1:0] base = (mm + (um <<< (FRAC - 5))) >>> (FRAC - 4);
    wire signed [WX+4:0] x16  = {1'b0, x, 4'b0000};
    assign d = x16 - base[WX+4:0];

    reg [12:0] conta;                       // samples of the seed left: two orbits
    wire       sem = (SEMENTE != 0) && (conta != 0);
    wire signed [WM:0]   dif  = xv - mm;
    wire signed [WM:0]   meio = 1;
    wire signed [WM:0]   passo = (dif + (meio <<< (KSH - 1))) >>> KSH;
    wire signed [WM-1:0] novo = sem ? xv : mm + passo[WM-1:0];

    always @(posedge clk) begin
        if (rst) conta <= 2 * NBC;
        else begin
            if (conta != 0) conta <= conta - 13'd1;
            mem[classe] <= novo;
        end
    end
endmodule
