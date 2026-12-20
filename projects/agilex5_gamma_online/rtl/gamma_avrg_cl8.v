// 8 channels: the moving average per class for N interleaved channels, in a pipeline (one memory of N x 64 averages, address slot & class, block memory with registered read; one adder per stage). The arithmetic
// is the one of gamma_avrg_cl, channel by channel: d = 16 x - m rounded to 1/16 ADC with the mean BEFORE the update, then
// m <- m + (((x 2^FRAC) - m) + 2^(KSH-1)) >> KSH (or the sample itself while seeding).
// Stages (edges after the sample): 1 the address and the sample registered; 2 the mean read (register of the block memory); 3 the mean
// registered again; 4 the difference to the sample with the rounding of the shift, and the mean rounded to 1/16 ADC; 5 the new mean and
// d; 6 the new mean written. The same address comes back N = 8 cycles later and is read at edge 10, after the write: no bypass.
// d leaves 5 cycles after its sample (LAT_D = 5 in gamma_par.json), with its slot, BCID and flag.
// SEMENTE = 1: in the first two orbits out of reset the sample itself is written. SEMENTE = 0: the memory starts from INIT (N x 64
// words, hexadecimal, FRAC fraction bits, word slot * 64 + class).
module gamma_avrg_cl8 #(
    parameter N       = 8,
    parameter WX      = 15,
    parameter FRAC    = 20,
    parameter KSH     = 16,
    parameter SEMENTE = 1,
    parameter NBC     = 3564,
    parameter INIT    = "gamma_media8.hex"
) (
    input                    clk,
    input                    rst,
    input           [WX-1:0] x,
    input              [2:0] slot,
    input             [11:0] bcid,
    input              [5:0] classe,
    input                    cheio_delta,
    input              [1:0] tipo,
    output reg signed [WX+4:0] d,
    output reg         [2:0] d_slot,
    output reg        [11:0] d_bcid,
    output reg               d_cheio_delta,
    output reg         [1:0] d_tipo,
    output reg               d_valido
);
    localparam WM = WX + FRAC + 1;
    (* ramstyle = "M20K" *) reg signed [WM-1:0] mem [0:N*64-1];
    integer k;
    initial begin
        for (k = 0; k < N * 64; k = k + 1) mem[k] = 0;
        if (SEMENTE == 0) $readmemh(INIT, mem);
    end

    // the stage registers: sample, address, slot, BCID, flag, valid
    reg [WX-1:0] x1, x2, x3, x4;
    reg    [8:0] a1, a2, a3, a4, a5;
    reg    [2:0] s1, s2, s3, s4;
    reg   [11:0] b1, b2, b3, b4;
    reg          c1, c2, c3, c4;
    reg    [1:0] p1, p2, p3, p4;                    // the type of a capture of this BC
    reg          v1, v2, v3, v4, v5;
    reg          e4;                                // seeding
    reg signed [WM-1:0] m2, m3, m4, novo5;
    reg signed [WM:0]   dif4;
    reg signed [WM-1:0] base4;

    reg [15:0] conta;                               // samples of the seed left: two orbits of N samples
    wire       sem = (SEMENTE != 0) && (conta != 0);

    wire signed [WM:0]   xr3  = {2'b00, x3, {FRAC{1'b0}}} | ({{WM{1'b0}}, 1'b1} << (KSH - 1));   // x 2^FRAC + 2^(KSH-1): no carry
    wire signed [WM-1:0] um   = 1;
    wire signed [WM:0]   passo4 = dif4 >>> KSH;
    wire signed [WM-1:0] xv4  = {1'b0, x4, {FRAC{1'b0}}};
    wire signed [WX+4:0] x16  = {1'b0, x4, 4'b0000};

    always @(posedge clk) begin
        x1 <= x;  a1 <= {slot, classe}; s1 <= slot; b1 <= bcid; c1 <= cheio_delta; p1 <= tipo;
        m2 <= mem[a1]; x2 <= x1; a2 <= a1; s2 <= s1; b2 <= b1; c2 <= c1; p2 <= p1;
        m3 <= m2;      x3 <= x2; a3 <= a2; s3 <= s2; b3 <= b2; c3 <= c2; p3 <= p2;
        dif4  <= xr3 - {m3[WM-1], m3};
        base4 <= (m3 + (um <<< (FRAC - 5))) >>> (FRAC - 4);
        m4 <= m3;      x4 <= x3; a4 <= a3; s4 <= s3; b4 <= b3; c4 <= c3; p4 <= p3; e4 <= sem;
        novo5 <= e4 ? xv4 : m4 + passo4[WM-1:0];
        a5 <= a4;
        d <= x16 - base4[WX+4:0]; d_slot <= s4; d_bcid <= b4; d_cheio_delta <= c4; d_tipo <= p4;
        if (rst) begin
            v1 <= 1'b0; v2 <= 1'b0; v3 <= 1'b0; v4 <= 1'b0; v5 <= 1'b0; d_valido <= 1'b0;
            conta <= 2 * N * NBC;
        end else begin
            v1 <= 1'b1; v2 <= v1; v3 <= v2; v4 <= v3; v5 <= v4; d_valido <= v4;
            if (v3 && conta != 0) conta <= conta - 16'd1;
            if (v5) mem[a5] <= novo5;
        end
    end
endmodule
