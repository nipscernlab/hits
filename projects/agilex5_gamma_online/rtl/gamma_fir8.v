// 8 channels: one filter in systolic form: the delay line spaces the taps by N - 1
// cycles, each product enters the chain of adders of the DSP blocks one cycle after the one before it, and the chain gives the sum of
// the M taps of one channel. Every tap is a DSP block of the Agilex 5 instantiated directly
// (tennm_mac, gamma_mac27), one product of 27 x 27 a block (d has 20 bits), with the input, the two pipeline
// and the output registers and the chain adder. Every tap keeps
// the weights of the N channels in a small memory (MLAB), read by the channel of the sample that reaches the DSP.
//   tap k holds d(t - k (N - 1)), of channel (slot of d + k) mod N; at the same edge the DSP registers it and the weight of that
//   channel is registered out of the memory.
//   The product of a tap reaches the output of its block 4 cycles later, and each block adds the chain of the next one a cycle later,
//   so the output of block 0 at cycle t is sum_k w_k d(t - 4 - k N), the channel of d(t - 4).
// y is registered one cycle later, rounded, y = (s + 2^(Q-1)) >> Q (1/16 ADC, no saturation), and zero unless the BC it estimates is
// filled (cheio, given with d, delayed here): y leaves 5 cycles after d.
// The copy writes the M weights of one channel (pesos, tap k at k WW) at address canal of every tap memory.
module gamma_fir8 #(
    parameter N  = 8,
    parameter M  = 5,
    parameter WD = 20,
    parameter WW = 18,
    parameter Q  = 15,
    parameter WY = 32
) (
    input                   clk,
    input      [M*WD-1:0]   taps,
    input             [2:0] d_slot,
    input                   cheio,
    input                   copia,
    input             [2:0] canal,
    input      [M*WW-1:0]   pesos,
    output reg signed [WY-1:0] y
);
    localparam WS = WD + WW + $clog2(M) + 1;

    // checks at elaboration: the slots are 3 bits (the address wraps at N = 8) and gamma_mac27 takes a weight of 18 bits and a d of 20
    generate
        if (N != 8) begin : erro_n
            gamma_erro_n_tem_de_ser_8 erro ();
        end
        if (WW != 18 || WD != 20) begin : erro_larguras
            gamma_erro_mac27_quer_peso_de_18_e_d_de_20_bits erro ();
        end
    endgenerate

    wire [63:0] cadeia [0:M];
    wire [63:0] s0;
    reg   [3:0] cd;
    assign cadeia[M] = 64'd0;
    genvar k;
    generate
        for (k = 0; k < M; k = k + 1) begin : tap
            (* ramstyle = "MLAB" *) reg signed [WW-1:0] mem [0:N-1];
            integer i;
            initial for (i = 0; i < N; i = i + 1) mem[i] = 0;
            localparam [2:0] KN = k % N;
            wire [2:0] ender = d_slot + KN;      // N = 8: the 3-bit sum wraps at N
            reg signed [WW-1:0] w;               // the weight, registered at the edge at which the DSP registers the tap
            always @(posedge clk) begin
                if (copia) mem[canal] <= pesos[k*WW +: WW];
                w <= mem[ender];
            end
            wire [63:0] res;
            gamma_mac27 #(.CADEIA(k != M - 1)) dsp (.clk(clk), .x(w), .y(taps[k*WD +: WD]), .chainin(cadeia[k+1]),
                                                  .chainout(cadeia[k]), .resulta(res));
            if (k == 0) begin : saida
                assign s0 = res;
            end
        end
    endgenerate

    wire signed [WS-1:0] s    = s0[WS-1:0];
    wire signed [WS-1:0] meio = 1;
    wire signed [WS-1:0] r    = (s + (meio <<< (Q - 1))) >>> Q;
    always @(posedge clk) begin
        cd <= {cd[2:0], cheio};
        y  <= cd[3] ? r[WY-1:0] : {WY{1'b0}};
    end
endmodule
