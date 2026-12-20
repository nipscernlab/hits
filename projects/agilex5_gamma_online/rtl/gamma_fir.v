// One channel: one filter in the direct form, combinational. y = (sum_q pesos[q] taps[q] + 2^(Q-1)) >> Q, in 1/16 ADC, with no
// saturation (the width holds any weights of WW bits and any d of WD bits); zero unless the BC it estimates is filled.
// The M products are summed by a balanced tree, ceil(log2 M) levels: written as a running sum, the synthesis chains the DSP blocks one
// after the other, and with M = 26 the chain alone took ~47 ns in Quartus Pro 26.3. The integer sum is the same in any order.
module gamma_fir #(
    parameter M  = 5,
    parameter WD = 20,
    parameter WW = 18,
    parameter Q  = 15,
    parameter WY = 32
) (
    input      [M*WD-1:0]   taps,
    input      [M*WW-1:0]   pesos,
    input                   cheio,
    output signed [WY-1:0]  y
);
    localparam WS = WD + WW + $clog2(M) + 1;
    localparam NL = $clog2(M);

    // the nodes of the tree, level by level: level L has cnt(L) nodes, from off(L) on
    function integer cnt(input integer L);
        cnt = (M + (1 << L) - 1) >> L;
    endfunction
    function integer off(input integer L);
        integer k;
        begin
            off = 0;
            for (k = 0; k < L; k = k + 1) off = off + cnt(k);
        end
    endfunction

    wire signed [WS-1:0] nd [0:off(NL + 1) - 1];
    genvar L, i;
    generate
        for (i = 0; i < M; i = i + 1) begin : produto
            wire signed [WD-1:0] a = taps[i*WD +: WD];
            wire signed [WW-1:0] b = pesos[i*WW +: WW];
            assign nd[i] = a * b;
        end
        for (L = 1; L <= NL; L = L + 1) begin : nivel
            for (i = 0; i < cnt(L); i = i + 1) begin : no
                if (2 * i + 1 < cnt(L - 1)) begin : soma
                    assign nd[off(L) + i] = nd[off(L - 1) + 2 * i] + nd[off(L - 1) + 2 * i + 1];
                end else begin : passa
                    assign nd[off(L) + i] = nd[off(L - 1) + 2 * i];
                end
            end
        end
    endgenerate

    wire signed [WS-1:0] meio = 1;
    wire signed [WS-1:0] s    = nd[off(NL)] + (meio <<< (Q - 1));
    wire signed [WS-1:0] r    = s >>> Q;
    assign y = cheio ? r[WY-1:0] : {WY{1'b0}};
endmodule
