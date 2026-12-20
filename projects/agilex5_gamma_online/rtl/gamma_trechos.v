// The statistics for SAPHO, in stretches of K gap samples. One module for one channel and for N channels: it acts only in the cycles with
// ev = 1 (one channel: always; N channels: the d of the chosen channel, once every N cycles). It is off the path of the filters: it only
// reads d.
//
// The gap samples of an orbit are numbered 0 to NG - 1 from BCID 0. At a request of SAPHO (the toggle of toma(0), already on this
// clock; taken as soon as no fim word is pending, at most one cycle later) the module waits for the next d of BCID 0 and, in that orbit,
//   - writes into a FIFO of two clocks in MLAB (gamma_fifo; SAPHO reads it with in(0), in(1) the empty flag) the gap samples of index js
//     to js + K - 1 (new) and the H = M - 1 before js (history, only to pair the first new ones), then one word with fim set. Word
//     {fim, hist, inicio, d}: inicio when the sample is the first written or the BC before it is not a gap BC (SAPHO pairs only
//     samples of the same stretch of the gap). js goes round by K at the end of each orbit, back to 0 after NG: one turn of
//     ceil(NG / K) requests sees each gap sample of an orbit once as new;
//   - in the orbit of the request with js = 0, sums d (Sp) and d^2 (Qp) over the peak BCs of filled bunches, the whole orbit. The square
//     in logic (the DSP blocks go to the filters), in PQ stages of registers, its sum PQ + 1 cycles after the sample. zera (bit
//     0 of the word of toma(0)) starts the sums from zero: the first request of a block, always with js = 0.
// The sums go to SAPHO on the five link words (palavras): the overflow bit, Sp hi and lo, Qp hi and lo (hi = sum >> 24, lo = sum mod
// 2^24), with no synchronizer. SAPHO reads them after the last request of a block, whose js is not 0 (a turn has ceil(NG / K) >= 2
// requests), so the sums are still while it reads.
// Each sum has the width given (the largest measured in the model plus one bit); a sum that leaves it sets the overflow bit, and SAPHO
// keeps the weights.
// Timing: the inputs are registered here, and the two bounds of the window (js - H and the end) are registers that change only at the
// end of an orbit (at 320 MHz the path from the mean through the window to the FIFO did not fit one cycle). The statistics see each d
// one cycle later; the request taken in a cycle sees the d of that cycle.
(* multstyle = "logic" *)
module gamma_trechos #(
    parameter WD   = 20,          // bits of d
    parameter WSP  = 26,          // bits of Sp, with sign (at most 56: the link words)
    parameter WQP  = 44,          // bits of Qp, with sign (at most 56)
    parameter NBC  = 3564,
    parameter K    = 32,          // new samples per stretch
    parameter H    = 4,           // samples of history (M - 1)
    parameter NG   = 327,         // gap samples per orbit (from the table)
    parameter PQ   = 3            // stages of the square
) (
    input                       clk,
    input                       rst,
    input                       clks,
    input                       pedido,       // toma(0), on this clock
    input                       zera,         // bit 0 of the word of toma(0): held by SAPHO until the request is taken
    input                       ev_i,         // this d is of the chosen channel
    input                [11:0] bcid_i,       // the BCID of d
    input  signed      [WD-1:0] d0_i,
    input                       cheio_i,      // the BC of d is the peak of a filled bunch
    input                       gap_i,        // the BC of d is a gap BC
    output reg                  aceito,       // valeu_0
    output           [5*32-1:0] palavras,     // the links 5 to 9 of SAPHO
    input                       rdreq,        // the FIFO, on the clock of SAPHO
    output                      rdempty,
    output             [WD+2:0] q
);
    localparam PARADO = 2'd0, ARMADO = 2'd1, CORRE = 2'd2;
    localparam WI = $clog2(NG + K + H + 1);
    localparam [WI-1:0] NGW = NG;
    localparam LEN = 1 << $clog2(K + H + 2);       // words of the FIFO, a power of two: K + H samples, the fim word and one spare

    // checks at elaboration: a module that does not exist stops the build with its name
    generate
        if (WSP > 56 || WQP > 56) begin : erro_soma
            gamma_erro_soma_maior_que_56_bits erro ();
        end
        if (NG <= K) begin : erro_trecho
            gamma_erro_um_turno_tem_de_ter_dois_trechos erro ();
        end
    endgenerate

    // the inputs, registered
    reg                 ev, cheio, gap, b0;
    reg signed [WD-1:0] d0;
    reg          [11:0] bcid;
    always @(posedge clk) begin
        ev <= rst ? 1'b0 : ev_i; d0 <= d0_i; cheio <= cheio_i; gap <= gap_i; bcid <= bcid_i; b0 <= (bcid_i == 12'd0);
    end

    // the request and the window of the stretch
    reg  [1:0]    est;
    reg           zl;                 // zera, latched with the request
    reg           gant;               // the BC before was a gap BC of this orbit
    reg           escreveu;           // a sample of this request was written
    reg           fimp, fimf;         // the window is over / the word with fim was written
    reg  [WI-1:0] gi;                 // the index of the next gap sample of the orbit
    reg  [WI-1:0] js, jlo, jfim;      // the first new index, the first written, one past the last new
    reg                  estouro;     // a sum left its width in this block
    reg signed [WSP-1:0] sp;
    reg signed [WQP-1:0] qp;
    wire          primeiro = (est == ARMADO) && ev && b0;
    wire          ativo    = ((est == CORRE) && ev) || primeiro;
    wire [WI-1:0] gic      = primeiro ? {WI{1'b0}} : gi;
    wire          janela   = ativo && gap && (gic >= jlo) && (gic < jfim) && !fimf;
    wire          novo     = gic >= js;
    wire          ultimo   = janela && (gic == jfim - 1'b1);
    wire          pico     = ativo && (js == 0) && cheio;

    // the square in PQ stages (Quartus moves the registers into the multiplier)
    reg signed [WD-1:0]   dq;
    reg                   eq;
    reg signed [2*WD-1:0] qd [0:PQ-1];
    reg        [PQ-1:0]   qe;
    integer i;
    always @(posedge clk) begin
        dq    <= d0;
        eq    <= pico;
        qd[0] <= dq * dq;
        qe[0] <= rst ? 1'b0 : eq;
        for (i = 1; i < PQ; i = i + 1) begin qd[i] <= qd[i-1]; qe[i] <= rst ? 1'b0 : qe[i-1]; end
    end
    wire signed [2*WD-1:0] quad = qd[PQ-1];
    wire                   qok  = qe[PQ-1];

    // the sum of the peaks one cycle after the sample (the path from ev through the sum to the overflow was among the
    // longest at 320 MHz): the term, the start of a block and the valid bit registered, the sum and its overflow in the next cycle
    reg                 v1, z1;
    reg signed [WD-1:0] p1;
    always @(posedge clk) begin
        v1 <= rst ? 1'b0 : ativo;
        z1 <= rst ? 1'b0 : (primeiro && zl);
        p1 <= pico ? d0 : {WD{1'b0}};
    end
    wire signed [WSP:0] nsp = (z1 ? 0 : sp) + p1;
    wire signed [WQP:0] nqp = qp + quad;
    wire                ovp = nsp[WSP] != nsp[WSP-1];
    wire                ovq = nqp[WQP] != nqp[WQP-1];

    // the FIFO: the word and the write are registered before it (the longest path at 320 MHz went from ev through the window to the
    // write of the MLAB), so each word enters the FIFO one cycle after its sample
    wire          wfim  = fimp && !fimf && !janela;
    wire          wrreq = janela || wfim;
    wire          ini   = !(gant && !primeiro && escreveu);
    wire [WD+2:0] data  = janela ? {1'b0, !novo, ini, d0} : {1'b1, 1'b0, 1'b0, {WD{1'b0}}};
    reg           wr_r;
    reg  [WD+2:0] data_r;
    always @(posedge clk) begin
        wr_r   <= rst ? 1'b0 : wrreq;
        data_r <= data;
    end
    gamma_fifo #(.WORD(WD + 3), .LENGTH(LEN)) fifo (.aclr(rst), .wrclk(clk), .data(data_r), .wrreq(wr_r), .rdclk(clks), .rdreq(rdreq),
                                                  .rdempty(rdempty), .q(q));

    // the overflow bit one cycle later: the conditions of this cycle registered, the bit decided in the next one (the second longest
    // path went from ev through the sum of Sp to the bit)
    reg zr, ovp_r, ovq_r;
    always @(posedge clk) begin
        zr    <= rst ? 1'b0 : z1;
        ovp_r <= rst ? 1'b0 : (v1 && ovp);
        ovq_r <= rst ? 1'b0 : (qok && ovq);
        if (rst)     estouro <= 1'b0;
        else if (zr) estouro <= ovp_r;                    // the first sample of a block starts the bit
        else         estouro <= estouro | ovp_r | ovq_r;
    end

    always @(posedge clk) begin
        if (rst) begin
            est <= PARADO; aceito <= 1'b0; zl <= 1'b0; gant <= 1'b0; escreveu <= 1'b0; fimp <= 1'b0; fimf <= 1'b0;
            gi <= 0; js <= 0; jlo <= 0; jfim <= (K > NG) ? NGW : K; sp <= 0; qp <= 0;
        end else begin
            // a request is taken only when no fim word is pending (in PARADO there is no window, so that is wfim): the fim word of the
            // request before is written first, and the new one starts clean (a check on the acceptance, off the path to the FIFO)
            if (est == PARADO && pedido != aceito && !(fimp && !fimf)) begin
                aceito <= pedido; zl <= zera; est <= ARMADO; fimp <= 1'b0; fimf <= 1'b0;
            end
            if (wfim) fimf <= 1'b1;
            // Qp in its own cycle (PQ + 1 after the sample); the zero of a block comes at primeiro, before any square of the block
            if (primeiro && zl) qp <= 0;
            else if (qok)       qp <= nqp[WQP-1:0];
            if (v1) sp <= nsp[WSP-1:0];
            if (ativo) begin
                gant     <= gap;
                gi       <= gap ? gic + 1'b1 : gic;
                escreveu <= primeiro ? janela : (escreveu | janela);
                if (ultimo) fimp <= 1'b1;
                if (primeiro) est <= CORRE;
                else if (bcid == NBC - 1) begin           // end of the orbit: the next stretch
                    est  <= PARADO;
                    js   <= (js + K >= NG) ? {WI{1'b0}} : js + K;
                    jlo  <= (js + K >= NG) ? {WI{1'b0}} : ((js + K >= H) ? js + K - H : {WI{1'b0}});
                    jfim <= (js + K >= NG) ? ((K > NG) ? NGW : K) : ((js + 2 * K > NG) ? NGW : js + 2 * K);
                end
            end
        end
    end

    // the link words
    wire signed [63:0] esp = sp;
    wire signed [63:0] eqp = qp;
    assign palavras[31:0]      = {31'd0, estouro};
    assign palavras[32 +: 32]  = esp[55:24];
    assign palavras[64 +: 32]  = {8'd0, esp[23:0]};
    assign palavras[96 +: 32]  = eqp[55:24];
    assign palavras[128 +: 32] = {8'd0, eqp[23:0]};
endmodule
