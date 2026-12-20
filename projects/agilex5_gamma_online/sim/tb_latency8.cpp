// The latency of the circuit of 8 channels (gamma_canais8), measured in Verilator with a model of the DSP block of the Agilex 5
// (GAMMA_MAC_MODEL, or the model of Quartus Pro). As tb_latency.cpp: the amplitude weights of every channel are a unit impulse at
// tap J (w_J = 2^QA), the phase weights zero; the sample x is constant except for one isolated sample (+A ADC) of channel C at BCID B0.
// One sample a cycle, slot = cycle mod 8, BCID = cycle / 8. The testbench finds the first cycle in which ya, with y_valido and
// y_slot = C, shows the isolated sample: latency of the circuit = that cycle - the cycle of the sample - 8 J (cycles of the 320 MHz
// clock; one BC = 8 cycles).
// Usage: Vgamma_canais8 <J> <C> <B0> <A>   (built as tb_latency.cpp, with the model of the DSP block; README.md of the project)
#include <cstdio>
#include <cstdlib>
#include "Vgamma_canais8.h"
#include "verilated.h"

double sc_time_stamp() { return 0; }

int main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);
    const int J = atoi(argv[1]), C = atoi(argv[2]), B0 = atoi(argv[3]), A = atoi(argv[4]);
    const int M = MTAPS, QA = QAMP, WW = 18, N = 8;
    Vgamma_canais8 *top = new Vgamma_canais8;
    long ciclo = 0;
    auto entradas = [&]() {
        top->slot = ciclo % N; top->bcid = (ciclo / N) % 3564; top->classe = 0; top->cheio_delta = 1; top->tipo = 0;
    };
    auto borda = [&](int clks) { entradas(); top->clk = 0; top->clks = 0; top->eval(); top->clk = 1; top->clks = clks; top->eval(); ciclo++; };
    top->rst = 1; top->rsts = 1; top->x = 1000; top->toma_0 = 0; top->toma_dado0 = 0; top->toma_2 = 0; top->toma_3 = 0;
    top->sout = 0; top->sout_en = 0; top->rdreq = 0;
    for (int i = 0; i < 4; i++) borda(1);
    top->rsts = 0;
    for (int q = 2 * M - 1; q >= 0; q--) {                 // the queue: M amplitude weights then M phase weights, oldest tap first
        long w = (q >= M && q - M == J) ? (1L << QA) : 0;
        top->sout = (unsigned)(w & ((1L << WW) - 1)); top->sout_en = 1; borda(1);
    }
    top->sout_en = 0; borda(0);
    top->rst = 0;
    for (int c = 0; c < N; c++) {                          // copy the queue into the address of every channel
        top->sout = c; top->sout_en = 2; borda(1); top->sout_en = 0;
        top->toma_3 = !top->toma_3;
        for (int i = 0; i < 6; i++) borda(0);
        if (top->valeu_3 != top->toma_3) { printf("the copy to channel %d was not taken\n", c); return 1; }
    }
    // run to the BCID of the isolated sample, a few orbits' worth of samples is not needed: the line and the pipeline are short
    long t_in = -1, visto = -1, base = 0;
    bool tem_base = false;
    const long fim = (long)(B0 + J + 20) * N;
    while (ciclo < fim) {
        entradas();
        bool alvo = ((ciclo / N) % 3564 == B0) && (ciclo % N == C);
        top->x = alvo ? 1000 + A : 1000;
        if (alvo) t_in = ciclo;
        top->clk = 0; top->clks = 0; top->eval();      // outputs of this cycle, before the edge
        if (top->y_valido && top->y_slot == C) {
            long ya = (long)(int)top->ya;
            if (t_in < 0 || ciclo <= t_in) { base = ya; tem_base = true; }
            else if (visto < 0 && tem_base && ya != base) {
                visto = ciclo;
                printf("cycle %ld: ya of channel %d = %ld (before %ld)\n", ciclo, C, ya, base);
            }
        }
        top->clk = 1; top->eval(); ciclo++;
    }
    printf("J %d channel %d: sample at cycle %ld, ya changes at cycle %ld; latency of the circuit = %ld cycles of 320 MHz\n", J, C, t_in,
           visto, visto - t_in - (long)J * N);
    delete top;
    return 0;
}
