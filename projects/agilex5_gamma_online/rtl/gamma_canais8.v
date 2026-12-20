// N = 8 channels interleaved on one clock, one sample a cycle (channel = slot), one SAPHO for all.
//   The path of the filters: the mean per class (gamma_avrg_cl8, one memory of N x 64), the delay line shared by the
//   two filters (taps N - 1 cycles apart), the two filters (gamma_fir8, the weights of the N channels in one MLAB per tap).
//   Off that path: the statistics of the chosen channel (gamma_trechos, acting in the cycles of the d of that channel), which only read
//   d, its BCID and its table bits (gap and cheio, bits 8 and 9 of the table, delayed with d by gamma_avrg_cl8 as tipo).
// Two clocks: clk the samples, clks SAPHO. The toggles of toma(0), toma(2) and toma(3) come to clk through two flip-flops; the valeu go
// back as levels. The data SAPHO sends only change before a request and are read after it: no synchronizer.
//   out(1)       the channel of the next stretches and of the next copy of the weights (a register on clks).
//   out(0)       pushes the queue of the 2 M weights (clks): the M amplitude weights, then the M phase weights, oldest tap first.
//   toma(0, z)   asks for a stretch of the chosen channel (z = 1: the first of a block, the sums of the peaks from zero); the stretch
//                comes through the FIFO (rdreq, rdempty, fq: in(0) and in(1) of SAPHO), the sums of the peaks on the links 5 to 9.
//   toma(2)      taken when the BCID counter reaches P_JANELA in slot 0, the first BC of the long gap seen by the filters.
//   toma(3)      copies the queue at once into the address of the channel of every tap memory, and is taken in the same cycle.
module gamma_canais8 #(
    parameter N        = 8,
    parameter M        = 5,
    parameter WX       = 15,
    parameter WW       = 18,
    parameter QA       = 15,
    parameter QB       = 15,
    parameter WYA      = 32,
    parameter WYB      = 32,
    parameter P_JANELA = 0,
    parameter SEMENTE  = 1,
    parameter NBC      = 3564,
    parameter INIT     = "gamma_media8.hex",
    parameter WSP      = 26,
    parameter WQP      = 44,
    parameter K        = 32,
    parameter NG       = 327,
    parameter WD       = WX + 5
) (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [WX-1:0] x,
    input              [2:0] slot,
    input             [11:0] bcid,
    input              [5:0] classe,
    input                    cheio_delta,
    input              [1:0] tipo,
    input                    toma_0,
    input                    toma_dado0,
    output                   valeu_0,
    input                    toma_2,
    output reg               valeu_2,
    input                    toma_3,
    output reg               valeu_3,
    input             [31:0] sout,
    input              [1:0] sout_en,
    output       [5*32-1:0]  palavras,
    input                    rdreq,
    output                   rdempty,
    output         [WD+2:0]  fq,
    output reg         [2:0] canal,
    output signed   [WD-1:0] d,
    output             [2:0] d_slot,
    output                   d_valido,
    output signed  [WYA-1:0] ya,
    output signed  [WYB-1:0] yb,
    output             [2:0] y_slot,
    output                   y_valido
);
    // the slots, the channel and the addresses of the memories are 3 bits: N = 8 only
    generate
        if (N != 8) begin : erro_n
            gamma_erro_n_tem_de_ser_8 erro ();
        end
    endgenerate

    wire [11:0] d_bcid;
    wire        d_cd;
    wire  [1:0] d_tipo;
    gamma_avrg_cl8 #(.N(N), .WX(WX), .SEMENTE(SEMENTE), .NBC(NBC), .INIT(INIT)) media (
        .clk(clk), .rst(rst), .x(x), .slot(slot), .bcid(bcid), .classe(classe), .cheio_delta(cheio_delta), .tipo(tipo),
        .d(d), .d_slot(d_slot), .d_bcid(d_bcid), .d_cheio_delta(d_cd), .d_tipo(d_tipo), .d_valido(d_valido));

    // the delay line: tap k is d of k (N - 1) cycles before
    localparam NL = (M - 1) * (N - 1);
    reg  [NL*WD-1:0] linha;
    wire [M*WD-1:0]  taps;
    always @(posedge clk) linha <= {linha[(NL-1)*WD-1:0], d};
    assign taps[WD-1:0] = d;
    genvar g;
    generate
        for (g = 1; g < M; g = g + 1) begin : tap
            assign taps[g*WD +: WD] = linha[(g*(N-1)-1)*WD +: WD];
        end
    endgenerate

    // on the clock of SAPHO: the queue of the weights and the channel
    reg [2*M*WW-1:0] fila;
    always @(posedge clks) begin
        if (rsts) begin
            fila  <= 0;
            canal <= 3'd0;
        end else begin
            if (sout_en[0]) fila  <= {fila[(2*M-1)*WW-1:0], sout[WW-1:0]};
            if (sout_en[1]) canal <= sout[2:0];
        end
    end

    // the requests of SAPHO on the clock of the samples
    reg [1:0] s0, s2, s3;
    wire      copia = (s3[1] != valeu_3);
    always @(posedge clk) begin
        if (rst) begin
            s0 <= 2'b00; s2 <= 2'b00; s3 <= 2'b00; valeu_2 <= 1'b0; valeu_3 <= 1'b0;
        end else begin
            s0 <= {s0[0], toma_0};
            s2 <= {s2[0], toma_2};
            s3 <= {s3[0], toma_3};
            if (s2[1] != valeu_2 && bcid == P_JANELA && slot == 3'd0) valeu_2 <= s2[1];
            if (copia) valeu_3 <= s3[1];
        end
    end

    gamma_fir8 #(.N(N), .M(M), .WD(WD), .WW(WW), .Q(QA), .WY(WYA)) fir_a (.clk(clk), .taps(taps), .d_slot(d_slot), .cheio(d_cd),
        .copia(copia), .canal(canal), .pesos(fila[2*M*WW-1:M*WW]), .y(ya));
    gamma_fir8 #(.N(N), .M(M), .WD(WD), .WW(WW), .Q(QB), .WY(WYB)) fir_b (.clk(clk), .taps(taps), .d_slot(d_slot), .cheio(d_cd),
        .copia(copia), .canal(canal), .pesos(fila[M*WW-1:0]), .y(yb));

    // the slot of the outputs: 5 cycles after d
    reg [2:0] ys [0:4];
    reg [4:0] yv;
    always @(posedge clk) begin
        ys[0] <= d_slot; ys[1] <= ys[0]; ys[2] <= ys[1]; ys[3] <= ys[2]; ys[4] <= ys[3];
        yv    <= rst ? 5'd0 : {yv[3:0], d_valido};
    end
    assign y_slot   = ys[4];
    assign y_valido = yv[4];

    // the statistics of the chosen channel: the stretches of the gap and the sums of the peaks
    gamma_trechos #(.WD(WD), .WSP(WSP), .WQP(WQP), .NBC(NBC), .K(K), .H(M - 1), .NG(NG), .PQ(3)) trechos (
        .clk(clk), .rst(rst), .clks(clks), .pedido(s0[1]), .zera(toma_dado0), .ev_i(d_valido && d_slot == canal), .bcid_i(d_bcid),
        .d0_i(d), .cheio_i(d_tipo[1]), .gap_i(d_tipo[0]), .aceito(valeu_0), .palavras(palavras), .rdreq(rdreq),
        .rdempty(rdempty), .q(fq));
endmodule
