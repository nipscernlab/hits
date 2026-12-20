module gamma_sapho8 (

input  clk, rst,
input  signed [31:0] in ,
output signed [31:0] out,
output [1:0] req_in,
output [1:0] out_en,
output toma_0,
input  valeu_0,
output toma_2,
input  valeu_2,
output toma_3,
input  valeu_3,
output cade_5,
input  taqui_5,
input  signed [31:0] cade_dado_5,
output cade_6,
input  taqui_6,
input  signed [31:0] cade_dado_6,
output cade_7,
input  taqui_7,
input  signed [31:0] cade_dado_7,
output cade_8,
input  taqui_8,
input  signed [31:0] cade_dado_8,
output cade_9,
input  taqui_9,
input  signed [31:0] cade_dado_9,
output signed [31:0] toma_dado);

/* verilator tracing_off */

wire itr = 1'b0;
wire cheguei;
wire [9:0] lk_toma, lk_cade, lk_valeu, lk_taqui;
wire [319:0] lk_cade_dado;
wire [31:0] lk_toma_dado;
assign toma_0 = lk_toma[0];
assign lk_valeu[0] = valeu_0;
assign lk_taqui[0] = 1'b0;
assign lk_cade_dado[31:0] = 0;
assign lk_valeu[1] = 1'b0;
assign lk_taqui[1] = 1'b0;
assign lk_cade_dado[63:32] = 0;
assign toma_2 = lk_toma[2];
assign lk_valeu[2] = valeu_2;
assign lk_taqui[2] = 1'b0;
assign lk_cade_dado[95:64] = 0;
assign toma_3 = lk_toma[3];
assign lk_valeu[3] = valeu_3;
assign lk_taqui[3] = 1'b0;
assign lk_cade_dado[127:96] = 0;
assign lk_valeu[4] = 1'b0;
assign lk_taqui[4] = 1'b0;
assign lk_cade_dado[159:128] = 0;
assign lk_valeu[5] = 1'b0;
assign cade_5 = lk_cade[5];
assign lk_taqui[5] = taqui_5;
assign lk_cade_dado[191:160] = cade_dado_5;
assign lk_valeu[6] = 1'b0;
assign cade_6 = lk_cade[6];
assign lk_taqui[6] = taqui_6;
assign lk_cade_dado[223:192] = cade_dado_6;
assign lk_valeu[7] = 1'b0;
assign cade_7 = lk_cade[7];
assign lk_taqui[7] = taqui_7;
assign lk_cade_dado[255:224] = cade_dado_7;
assign lk_valeu[8] = 1'b0;
assign cade_8 = lk_cade[8];
assign lk_taqui[8] = taqui_8;
assign lk_cade_dado[287:256] = cade_dado_8;
assign lk_valeu[9] = 1'b0;
assign cade_9 = lk_cade[9];
assign lk_taqui[9] = taqui_9;
assign lk_cade_dado[319:288] = cade_dado_9;
assign toma_dado = lk_toma_dado;
wire proc_req_in, proc_out_en;
wire [0:0] addr_in;
wire [0:0] addr_out;

`ifdef __ICARUS__
 `ifndef YANC_SIM_VIS
  `define YANC_SIM_VIS
 `endif
`endif
`ifdef YANC_TRACE
 `ifndef YANC_SIM_VIS
  `define YANC_SIM_VIS
 `endif
`endif

`ifdef YANC_SIM_VIS
wire mem_wr;
wire [9:0] mem_addr_wr;
wire [31:0] mem_data_wr;
wire [9:0] pc_sim_val;
`endif

processor#(.NUBITS(32),
.NBMANT(23),
.NBEXPO(8),
.NBOPER(10),
.NUGAIN(1),
.MDATAS(998),
.MINSTS(919),
.SDEPTH(3),
.DDEPTH(3),
.NBIOIN(1),
.NBIOOU(1),
.FFTSIZ(3),
.FROUND(1),
.NLINK(10),
.TOMS(10'b0000001101),
.CADS(10'b1111100000),
.LSYNC(10'b0000000000),
.LOD(1),
.SET(1),
.OUT(1),
.P_LOD(1),
.STI(1),
.INC(1),
.LES(1),
.JIZ(1),
.TOM(1),
.INN(1),
.JNZ(1),
.SHR(1),
.EQU(1),
.AND(1),
.SHL(1),
.S_SRS(1),
.ADD(1),
.NEG_M(1),
.LDI(1),
.MLT(1),
.S_ADD(1),
.S_SHL(1),
.SRS(1),
.GRE(1),
.CAD(1),
.CAL(1),
.BOT(1),
.ORR(1),
.F_MLT(1),
.F_SU2(1),
.S_ORR(1),
.PSH(1),
.SF_MLT(1),
.F_GRE(1),
.SET_P(1),
.I2F_M(1),
.P_I2F_M(1),
.SF_ADD(1),
.F_LES(1),
.F_SU1(1),
.F_ADD(1),
.F2I_M(1),
.SF_SU2(1),
.P_NEG_M(1),
.DFILE("gamma_sapho8_data.mif"),
.IFILE("gamma_sapho8_inst.mif"))

`ifdef YANC_SIM_VIS
p_gamma_sapho8 (clk, rst, in, out, addr_in, addr_out, proc_req_in, proc_out_en, itr, cheguei, lk_toma, lk_cade, lk_valeu, lk_taqui, lk_cade_dado, lk_toma_dado, mem_wr, mem_addr_wr, mem_data_wr, pc_sim_val);
`else
p_gamma_sapho8 (clk, rst, in, out, addr_in, addr_out, proc_req_in, proc_out_en, itr, cheguei, lk_toma, lk_cade, lk_valeu, lk_taqui, lk_cade_dado, lk_toma_dado);
`endif

addr_dec #(2) dec_in (proc_req_in, addr_in , req_in);
addr_dec #(2) dec_out(proc_out_en, addr_out, out_en);

/* verilator tracing_on */

// ----------------------------------------------------------------------------
// Simulation -----------------------------------------------------------------
// ----------------------------------------------------------------------------

`ifdef YANC_SIM_VIS

// I/O ------------------------------------------------------------------------

reg signed [31:0] in_sim_0 = 0;
reg req_in_sim_0 = 0;
reg signed [31:0] in_sim_1 = 0;
reg req_in_sim_1 = 0;

reg signed [31:0] out_sig_0 = 0;
reg out_en_sim_0 = 0;
reg signed [31:0] out_sig_1 = 0;
reg out_en_sim_1 = 0;

always @ (posedge clk) begin
   if (req_in[0]) in_sim_0 <= in;
   if (req_in[1]) in_sim_1 <= in;
end
always @ (*) begin
   req_in_sim_0 = req_in[0];
   req_in_sim_1 = req_in[1];
end

always @ (posedge clk) begin
   if (out_en[0]) out_sig_0 <= out;
   if (out_en[1]) out_sig_1 <= out;
end
always @ (*) begin
   out_en_sim_0 = out_en[0];
   out_en_sim_1 = out_en[1];
end

// variables ------------------------------------------------------------------

/* verilator tracing_off */  // float decode helpers (not traced)
reg signed [23:0] sm_me2; always @ (*) sm_me2 = (mem_data_wr[31]) ? -$signed({1'b0, mem_data_wr[22:0]}) : $signed({1'b0, mem_data_wr[22:0]});
reg signed [7:0] e_me2; always @ (*)  e_me2 = $signed(mem_data_wr[30:23]);
/* verilator tracing_on */

reg [31:0] me1_f_main_v_ch_e_ = 0;
reg [31:0] me1_f_global_v_sdh_e_ = 0;
reg [31:0] me1_f_global_v_sdl_e_ = 0;
reg [31:0] me1_f_global_v_sph_e_ = 0;
reg [31:0] me1_f_global_v_spl_e_ = 0;
reg [31:0] me1_f_global_v_qph_e_ = 0;
reg [31:0] me1_f_global_v_qpl_e_ = 0;
reg [31:0] me1_f_main_v_k_e_ = 0;
reg [31:0] me1_f_main_v_ob_e_ = 0;
reg [31:0] me1_f_main_v_p_e_ = 0;
reg [31:0] me1_f_main_v_cn_e_ = 0;
reg [31:0] me1_f_main_v_l_e_ = 0;
reg [31:0] me1_f_main_v_kr_e_ = 0;
reg [31:0] me1_f_main_v_fim_e_ = 0;
reg [31:0] me1_f_main_v_w_e_ = 0;
reg [31:0] me1_f_main_v_dx_e_ = 0;
reg [31:0] me1_f_main_v_lx_e_ = 0;
reg [31:0] me1_f_main_v_hx_e_ = 0;
reg [31:0] me1_f_main_v_lm_e_ = 0;
reg [31:0] me1_f_main_v_q_e_ = 0;
reg [31:0] me1_f_main_v_ov_e_ = 0;
reg [31:0] me1_f_main_v_ok_e_ = 0;
reg [31:0] me1_f_inv_v_w_e_ = 0;
reg [31:0] me1_f_inv_v_sg_e_ = 0;
reg [31:0] me1_f_inv_v_e_e_ = 0;
real me2_f_inv_v_m_e_ = 0.0;
real me2_f_inv_v_x_e_ = 0.0;
reg [31:0] me1_f_inv_v_ex_e_ = 0;
reg [31:0] me1_f_ldl_v_bj_e_ = 0;
reg [31:0] me1_f_ldl_v_j_e_ = 0;
real me2_f_ldl_v_acc_e_ = 0.0;
reg [31:0] me1_f_ldl_v_q_e_ = 0;
reg [31:0] me1_f_global_v_PIV_e_ = 0;
real me2_f_ldl_v_di_e_ = 0.0;
reg [31:0] me1_f_ldl_v_rb_e_ = 0;
reg [31:0] me1_f_ldl_v_r_e_ = 0;
reg [31:0] me1_f_resolve_v_rb_e_ = 0;
reg [31:0] me1_f_resolve_v_r_e_ = 0;
real me2_f_resolve_v_acc_e_ = 0.0;
reg [31:0] me1_f_resolve_v_kk_e_ = 0;
reg [31:0] me1_f_resolve_v_q_e_ = 0;
reg [31:0] me1_f_resolve_v_kb_e_ = 0;
reg [31:0] me1_f_f64_v_l_e_ = 0;
reg [31:0] me1_f_f64_v_h_e_ = 0;
real me2_f_inteiro_v_x_e_ = 0.0;
real me2_f_calcula_v_mu2_e_ = 0.0;
real me2_f_calcula_v_mu_e_ = 0.0;
reg [31:0] me1_f_calcula_v_k_e_ = 0;
real me2_f_calcula_v_ip_e_ = 0.0;
real me2_f_calcula_v_mp_e_ = 0.0;
real me2_f_calcula_v_vr_e_ = 0.0;
real me2_f_calcula_v_c0_e_ = 0.0;
real me2_f_calcula_v_t_e_ = 0.0;
reg [31:0] me1_f_calcula_v_fs_e_ = 0;
real me2_f_calcula_v_ic_e_ = 0.0;
real me2_f_calcula_v_tsa_e_ = 0.0;
real me2_f_calcula_v_alpha_e_ = 0.0;
real me2_f_calcula_v_beta_e_ = 0.0;
reg [31:0] me1_f_calcula_v_bq_e_ = 0;
reg [31:0] me1_f_calcula_v_r_e_ = 0;
reg [31:0] me1_f_calcula_v_c_e_ = 0;
real me2_f_calcula_v_gm_e_ = 0.0;
reg [31:0] me1_f_calcula_v_jlo_e_ = 0;
reg [31:0] me1_f_calcula_v_jhi_e_ = 0;
reg [31:0] me1_f_calcula_v_j2_e_ = 0;
reg [31:0] me1_f_calcula_v_so_e_ = 0;
real me2_f_calcula_v_sn_e_ = 0.0;
real me2_f_calcula_v_sa_e_ = 0.0;
real me2_f_calcula_v_s00_e_ = 0.0;
real me2_f_calcula_v_s01_e_ = 0.0;
real me2_f_calcula_v_s10_e_ = 0.0;
real me2_f_calcula_v_s11_e_ = 0.0;
real me2_f_calcula_v_det_e_ = 0.0;
real me2_f_calcula_v_sb_e_ = 0.0;

always @ (posedge clk) begin
   if (mem_addr_wr == 921 && mem_wr) me1_f_main_v_ch_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 7 || pc_sim_val == 177 || pc_sim_val == 240)) me1_f_global_v_sdh_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 8 || pc_sim_val == 88 || pc_sim_val == 180 || pc_sim_val == 243)) me1_f_global_v_sdl_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 9 || pc_sim_val == 247)) me1_f_global_v_sph_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 10 || pc_sim_val == 249)) me1_f_global_v_spl_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 11 || pc_sim_val == 251)) me1_f_global_v_qph_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 12 || pc_sim_val == 253)) me1_f_global_v_qpl_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 13 || pc_sim_val == 21)) me1_f_main_v_k_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 24 || pc_sim_val == 192)) me1_f_main_v_ob_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 25 || pc_sim_val == 184 || pc_sim_val == 187)) me1_f_main_v_p_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 26 || pc_sim_val == 129 || pc_sim_val == 182)) me1_f_main_v_cn_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 27 || pc_sim_val == 35 || pc_sim_val == 98 || pc_sim_val == 127 || pc_sim_val == 132 || pc_sim_val == 172 || pc_sim_val == 195 || pc_sim_val == 235)) me1_f_main_v_l_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 45 || pc_sim_val == 61 || pc_sim_val == 71)) me1_f_main_v_kr_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 46 || pc_sim_val == 53)) me1_f_main_v_fim_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 50)) me1_f_main_v_w_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 66)) me1_f_main_v_dx_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 80)) me1_f_main_v_lx_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 85)) me1_f_main_v_hx_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 90 || pc_sim_val == 94)) me1_f_main_v_lm_e_ <= $signed(mem_data_wr);
   if (mem_addr_wr == 944 && mem_wr) me1_f_main_v_q_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 245)) me1_f_main_v_ov_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 257 || pc_sim_val == 260)) me1_f_main_v_ok_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 279 || pc_sim_val == 295 || pc_sim_val == 312 || pc_sim_val == 336)) me1_f_inv_v_w_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 282)) me1_f_inv_v_sg_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 286 || pc_sim_val == 291)) me1_f_inv_v_e_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 296)) me2_f_inv_v_m_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 299 || pc_sim_val == 303 || pc_sim_val == 307 || pc_sim_val == 311 || pc_sim_val == 337)) me2_f_inv_v_x_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 316 || pc_sim_val == 321 || pc_sim_val == 325)) me1_f_inv_v_ex_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 340 || pc_sim_val == 431)) me1_f_ldl_v_bj_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 341 || pc_sim_val == 433)) me1_f_ldl_v_j_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 345 || pc_sim_val == 360 || pc_sim_val == 397 || pc_sim_val == 414)) me2_f_ldl_v_acc_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 347 || pc_sim_val == 362 || pc_sim_val == 399 || pc_sim_val == 416)) me1_f_ldl_v_q_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 370 || pc_sim_val == 376 || pc_sim_val == 543)) me1_f_global_v_PIV_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 380)) me2_f_ldl_v_di_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 387 || pc_sim_val == 425)) me1_f_ldl_v_rb_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 390 || pc_sim_val == 427)) me1_f_ldl_v_r_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 437 || pc_sim_val == 463 || pc_sim_val == 468 || pc_sim_val == 508)) me1_f_resolve_v_rb_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 438 || pc_sim_val == 465 || pc_sim_val == 473)) me1_f_resolve_v_r_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 441 || pc_sim_val == 454 || pc_sim_val == 478 || pc_sim_val == 496)) me2_f_resolve_v_acc_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 443 || pc_sim_val == 456 || pc_sim_val == 485 || pc_sim_val == 502)) me1_f_resolve_v_kk_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 470 || pc_sim_val == 510)) me1_f_resolve_v_q_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 482 || pc_sim_val == 500)) me1_f_resolve_v_kb_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 513)) me1_f_f64_v_l_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 514)) me1_f_f64_v_h_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 520 || pc_sim_val == 535 || pc_sim_val == 539)) me2_f_inteiro_v_x_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 550)) me2_f_calcula_v_mu2_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 548)) me2_f_calcula_v_mu_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 976 && mem_wr) me1_f_calcula_v_k_e_ <= $signed(mem_data_wr);
   if (mem_addr_wr == 978 && mem_wr) me2_f_calcula_v_ip_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 979 && mem_wr) me2_f_calcula_v_mp_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 581)) me2_f_calcula_v_vr_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 980 && mem_wr) me2_f_calcula_v_c0_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 982 && mem_wr) me2_f_calcula_v_t_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 624 || pc_sim_val == 841)) me1_f_calcula_v_fs_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 612)) me2_f_calcula_v_ic_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 985 && mem_wr) me2_f_calcula_v_tsa_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 638)) me2_f_calcula_v_alpha_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 641)) me2_f_calcula_v_beta_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 653 || pc_sim_val == 746)) me1_f_calcula_v_bq_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 654 || pc_sim_val == 748)) me1_f_calcula_v_r_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 656 || pc_sim_val == 742)) me1_f_calcula_v_c_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 662 || pc_sim_val == 707 || pc_sim_val == 729)) me2_f_calcula_v_gm_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 664 || pc_sim_val == 668)) me1_f_calcula_v_jlo_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 671 || pc_sim_val == 675)) me1_f_calcula_v_jhi_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 679 || pc_sim_val == 709 || pc_sim_val == 711 || pc_sim_val == 731)) me1_f_calcula_v_j2_e_ <= $signed(mem_data_wr);
   if (mem_addr_wr == 989 && mem_wr) me1_f_calcula_v_so_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 799 || pc_sim_val == 809)) me2_f_calcula_v_sn_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 993 && mem_wr) me2_f_calcula_v_sa_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 994 && mem_wr) me2_f_calcula_v_s00_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 845 || pc_sim_val == 865)) me2_f_calcula_v_s01_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 995 && mem_wr) me2_f_calcula_v_s10_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 847 || pc_sim_val == 883)) me2_f_calcula_v_s11_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 892)) me2_f_calcula_v_det_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 997 && mem_wr) me2_f_calcula_v_sb_e_ <= sm_me2*$pow(2.0,e_me2);
end

// instructions ---------------------------------------------------------------

reg [31:0] valr2=0;
/* verilator tracing_off */
reg [31:0] valr1 /* verilator public_flat */=0;
reg [31:0] valr3 /* verilator public_flat */=0;
reg [31:0] valr4 /* verilator public_flat */=0;
reg [31:0] valr5 /* verilator public_flat */=0;
reg [31:0] valr6 /* verilator public_flat */=0;
reg [31:0] valr7 /* verilator public_flat */=0;
reg [31:0] valr8 /* verilator public_flat */=0;
reg [31:0] valr9 /* verilator public_flat */=0;
reg [31:0] valr10 /* verilator public_flat */=0;
/* verilator tracing_on */

reg [19:0] min [0:919-1];

/* verilator tracing_off */ reg signed [19:0] linetab /* verilator public_flat */ =-1; /* verilator tracing_on */
reg signed [19:0] linetabs=-1;

initial	$readmemb("pc_gamma_sapho8_mem.txt",min);

always @ (posedge clk) begin
if (pc_sim_val < 919) linetab <= min[pc_sim_val];
linetabs <= linetab;   
valr1    <= {{(22){1'b0}}, pc_sim_val};
valr2    <= valr1;
valr3    <= valr2;
valr4    <= valr3;
valr5    <= valr4;
valr6    <= valr5;
valr7    <= valr6;
valr8    <= valr7;
valr9    <= valr8;
valr10   <= valr9;
end

`endif

endmodule
