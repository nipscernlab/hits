// One channel: the circuit of the gamma online filter (the statistics of the gap in stretches of 32 samples).
//   The path of the filters: the mean per class (gamma_avrg_cl: d = 16 r - the mean of the class of the BCID), the delay line (gamma_linha),
//   the two filters on the same line (gamma_fir: amplitude ya, phase yb), zero unless the BC they estimate is filled.
//   Off that path: the statistics for SAPHO (gamma_trechos, the stretches of the gap in a FIFO and the sums of the peaks), which only
//   read d.
// Two clocks: clk the samples (one sample a cycle), clks SAPHO.
//   toma(0) and toma(2) of SAPHO are level toggles, brought to clk through two flip-flops; valeu_0 and valeu_2 go back as levels.
//   toma(0, zera) asks for a stretch; zera (bit 0 of its word) is read with no synchronizer, as SAPHO holds it until the request is
//   taken. The stretch comes through the FIFO (rdreq, rdempty, fq on clks: in(0) and in(1) of SAPHO); the sums of the peaks on the
//   links 5 to 9 (palavras): the overflow bit, Sp hi and lo, Qp hi and lo (hi = sum >> 24, lo = sum mod 2^24).
//   toma(2) is taken when the BCID counter reaches P_JANELA, the first BC of the long gap seen by the filters.
//   The 2 M weights are a queue on clks, pushed by each out(0) of SAPHO, with no pointer and no synchronizer: SAPHO writes the M
//   amplitude weights and then the M phase weights, oldest tap first, inside the long gap, where the output is zero.
module gamma_canal #(
    parameter M        = 5,
    parameter WX       = 15,
    parameter WW       = 18,
    parameter QA       = 15,
    parameter QB       = 15,
    parameter WYA      = 32,
    parameter WYB      = 32,
    parameter P_JANELA = 0,
    parameter WSP      = 26,
    parameter WQP      = 44,
    parameter K        = 32,
    parameter NG       = 327,
    parameter SEMENTE  = 1,
    parameter NBC      = 3564,
    parameter INIT     = "gamma_media.hex",
    parameter WD       = WX + 5
) (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [WX-1:0] x,
    input             [11:0] bcid,
    input              [5:0] classe,
    input                    cheio,
    input                    cheio_delta,
    input                    gap,
    input                    toma_0,
    input                    toma_dado0,
    output                   valeu_0,
    input                    toma_2,
    output reg               valeu_2,
    input             [31:0] sout,
    input                    sout_en,
    output         [5*32-1:0] palavras,
    input                    rdreq,
    output                   rdempty,
    output         [WD+2:0]  fq,
    output signed  [WD-1:0]  d,
    output signed [WYA-1:0]  ya,
    output signed [WYB-1:0]  yb
);
    // the path of the filters
    wire [M*WD-1:0] taps;
    gamma_avrg_cl #(.WX(WX), .SEMENTE(SEMENTE), .NBC(NBC), .INIT(INIT)) media (.clk(clk), .rst(rst), .x(x), .classe(classe), .d(d));
    gamma_linha   #(.M(M), .WD(WD)) linha (.clk(clk), .rst(rst), .d(d), .taps(taps));

    // the weights: a queue on the clock of SAPHO; the last M written are the phase, the M before them the amplitude
    reg [2*M*WW-1:0] fila;
    always @(posedge clks) begin
        if (rsts)         fila <= 0;
        else if (sout_en) fila <= {fila[(2*M-1)*WW-1:0], sout[WW-1:0]};
    end
    gamma_fir #(.M(M), .WD(WD), .WW(WW), .Q(QA), .WY(WYA)) fir_a (.taps(taps), .pesos(fila[2*M*WW-1:M*WW]), .cheio(cheio_delta), .y(ya));
    gamma_fir #(.M(M), .WD(WD), .WW(WW), .Q(QB), .WY(WYB)) fir_b (.taps(taps), .pesos(fila[M*WW-1:0]),      .cheio(cheio_delta), .y(yb));

    // the requests of SAPHO on the clock of the samples
    reg [1:0] s0, s2;
    always @(posedge clk) begin
        if (rst) begin
            s0 <= 2'b00; s2 <= 2'b00; valeu_2 <= 1'b0;
        end else begin
            s0 <= {s0[0], toma_0};
            s2 <= {s2[0], toma_2};
            if (s2[1] != valeu_2 && bcid == P_JANELA) valeu_2 <= s2[1];
        end
    end

    // the statistics: the stretches of the gap and the sums of the peaks
    gamma_trechos #(.WD(WD), .WSP(WSP), .WQP(WQP), .NBC(NBC), .K(K), .H(M - 1), .NG(NG), .PQ(1)) trechos (
        .clk(clk), .rst(rst), .clks(clks), .pedido(s0[1]), .zera(toma_dado0), .ev_i(1'b1), .bcid_i(bcid), .d0_i(d), .cheio_i(cheio),
        .gap_i(gap), .aceito(valeu_0), .palavras(palavras), .rdreq(rdreq), .rdempty(rdempty), .q(fq));
endmodule
