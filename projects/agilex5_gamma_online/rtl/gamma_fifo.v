// The FIFO of two clocks of the stretches, in MLAB. The same behaviour as myDCFIFO of
// the yanc (Gray pointers through two flip-flops each way, show-ahead read, a write into a full FIFO refused), written here only to
// carry the ramstyle attribute: with myDCFIFO Quartus put the memory in a M20K. The read is combinational, which an MLAB allows.
module gamma_fifo #(
    parameter WORD   = 22,
    parameter LENGTH = 512
) (
    input                   aclr,
    input                   wrclk,
    input        [WORD-1:0] data,
    input                   wrreq,
    input                   rdclk,
    input                   rdreq,
    output                  rdempty,
    output       [WORD-1:0] q
);
    localparam A = $clog2(LENGTH);
    (* ramstyle = "MLAB, no_rw_check" *) reg [WORD-1:0] mem [0:LENGTH-1];

    function [A:0] gray2bin(input [A:0] g);
        integer i;
        begin
            gray2bin[A] = g[A];
            for (i = A - 1; i >= 0; i = i - 1) gray2bin[i] = gray2bin[i+1] ^ g[i];
        end
    endfunction

    reg [A:0] wbin = 0, wgray = 0, rbin = 0, rgray = 0;
    reg [A:0] rg1 = 0, rg2 = 0, wg1 = 0, wg2 = 0;
    reg [1:0] wrst_s = 2'b11, rrst_s = 2'b11;
    always @(posedge wrclk or posedge aclr) if (aclr) wrst_s <= 2'b11; else wrst_s <= {wrst_s[0], 1'b0};
    always @(posedge rdclk or posedge aclr) if (aclr) rrst_s <= 2'b11; else rrst_s <= {rrst_s[0], 1'b0};
    wire wrst = wrst_s[1], rrst = rrst_s[1];

    wire [A:0] rb_w   = gray2bin(rg2);
    wire       wrfull = (wbin[A] != rb_w[A]) && (wbin[A-1:0] == rb_w[A-1:0]);
    wire       wput   = wrreq && !wrfull;
    wire [A:0] wnext  = wbin + 1'b1;
    always @(posedge wrclk) begin
        if (wput) mem[wbin[A-1:0]] <= data;
        if (wrst) begin
            wbin <= 0; wgray <= 0; rg1 <= 0; rg2 <= 0;
        end else begin
            rg1 <= rgray; rg2 <= rg1;
            if (wput) begin wbin <= wnext; wgray <= wnext ^ (wnext >> 1); end
        end
    end

    assign rdempty = (rgray == wg2);
    wire       rget  = rdreq && !rdempty;
    wire [A:0] rnext = rbin + 1'b1;
    assign q = mem[rbin[A-1:0]];
    always @(posedge rdclk) begin
        if (rrst) begin
            rbin <= 0; rgray <= 0; wg1 <= 0; wg2 <= 0;
        end else begin
            wg1 <= wgray; wg2 <= wg1;
            if (rget) begin rbin <= rnext; rgray <= rnext ^ (rnext >> 1); end
        end
    end
endmodule
