// The latency of the circuit of one channel (gamma_canal), measured in Verilator. The weights of the amplitude filter are a unit impulse at tap J (w_J = 2^QA, the others zero) and the
// phase filter is zero; the sample x is constant except for one isolated sample (a step of +A ADC) at cycle N0. d = 16 x - mean, so
// ya = d of the sample J cycles before. The testbench prints, cycle by cycle, x applied before the edge and ya read before the same edge
// (combinational paths settle within the cycle), and the cycle in which ya first shows the isolated sample: latency of the circuit =
// that cycle - N0 - J (0 if nothing registered lies between the port x and the port ya).
// Usage: Vgamma_canal <J> <N0> <A>   (built with -GM=<M> -GQA=<QA> -CFLAGS -DMTAPS=<M> -CFLAGS -DQAMP=<QA>; README.md of the project)
#include <cstdio>
#include <cstdlib>
#include "Vgamma_canal.h"
#include "verilated.h"

double sc_time_stamp() { return 0; }   // the time of the old interface, which this Verilator still links

int main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);
    const int J = atoi(argv[1]), N0 = atoi(argv[2]), A = atoi(argv[3]);
    const int M = MTAPS, QA = QAMP, WW = 18;
    Vgamma_canal *top = new Vgamma_canal;
    auto passo = [&](int clk, int clks) { top->clk = clk; top->clks = clks; top->eval(); };
    top->rst = 1; top->rsts = 1; top->x = 1000; top->classe = 0; top->bcid = 0; top->cheio = 1; top->cheio_delta = 1; top->gap = 0;
    top->toma_0 = 0; top->toma_dado0 = 0; top->toma_2 = 0; top->sout = 0; top->sout_en = 0; top->rdreq = 0;
    for (int i = 0; i < 4; i++) { passo(0, 0); passo(1, 1); }
    top->rsts = 0;
    // the queue: M amplitude weights then M phase weights, oldest tap (M - 1) first
    for (int q = 2 * M - 1; q >= 0; q--) {
        int tap = q - M;                                  // amplitude for q >= M: tap = q - M
        long w = (q >= M && tap == J) ? (1L << QA) : 0;
        top->sout = (unsigned)(w & ((1L << WW) - 1)); top->sout_en = 1;
        passo(0, 0); passo(0, 1);
    }
    top->sout_en = 0; passo(0, 0);
    top->rst = 0;
    long base = -1;
    int visto = -1;
    for (int t = 0; t < N0 + J + 40; t++) {
        top->x = (t == N0) ? 1000 + A : 1000;
        passo(0, 0);                                      // inputs settle, combinational outputs of this cycle
        long ya = (long)(int)top->ya;
        if (t == N0 - 1) base = ya;
        if (t >= N0 && visto < 0 && ya != base) visto = t;
        if (t >= N0 - 2 && t <= N0 + J + 3) printf("cycle %d x %d ya %ld\n", t, (int)top->x, ya);
        passo(1, 0);                                      // the edge
    }
    printf("J %d N0 %d: ya changes at cycle %d; latency of the circuit = %d cycles\n", J, N0, visto, visto - N0 - J);
    delete top;
    return 0;
}
