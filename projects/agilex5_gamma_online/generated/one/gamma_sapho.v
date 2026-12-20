module gamma_sapho (

input  clk, rst,
input  signed [31:0] in ,
output signed [31:0] out,
output [1:0] req_in,
output [0:0] out_en,
output toma_0,
input  valeu_0,
output toma_2,
input  valeu_2,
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
assign lk_valeu[3] = 1'b0;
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
.MDATAS(997),
.MINSTS(909),
.SDEPTH(3),
.DDEPTH(3),
.NBIOIN(1),
.NBIOOU(1),
.FFTSIZ(3),
.FROUND(1),
.NLINK(10),
.TOMS(10'b0000000101),
.CADS(10'b1111100000),
.LSYNC(10'b0000000000),
.LOD(1),
.SET(1),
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
.DFILE("gamma_sapho_data.mif"),
.IFILE("gamma_sapho_inst.mif"))

`ifdef YANC_SIM_VIS
p_gamma_sapho (clk, rst, in, out, addr_in, addr_out, proc_req_in, proc_out_en, itr, cheguei, lk_toma, lk_cade, lk_valeu, lk_taqui, lk_cade_dado, lk_toma_dado, mem_wr, mem_addr_wr, mem_data_wr, pc_sim_val);
`else
p_gamma_sapho (clk, rst, in, out, addr_in, addr_out, proc_req_in, proc_out_en, itr, cheguei, lk_toma, lk_cade, lk_valeu, lk_taqui, lk_cade_dado, lk_toma_dado);
`endif

addr_dec #(2) dec_in (proc_req_in, addr_in , req_in);
assign out_en = proc_out_en;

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
end
always @ (*) begin
   out_en_sim_0 = out_en[0];
end

// variables ------------------------------------------------------------------

/* verilator tracing_off */  // float decode helpers (not traced)
reg signed [23:0] sm_me2; always @ (*) sm_me2 = (mem_data_wr[31]) ? -$signed({1'b0, mem_data_wr[22:0]}) : $signed({1'b0, mem_data_wr[22:0]});
reg signed [7:0] e_me2; always @ (*)  e_me2 = $signed(mem_data_wr[30:23]);
/* verilator tracing_on */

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
   if (mem_wr && (pc_sim_val == 3 || pc_sim_val == 173 || pc_sim_val == 236)) me1_f_global_v_sdh_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 4 || pc_sim_val == 84 || pc_sim_val == 176 || pc_sim_val == 239)) me1_f_global_v_sdl_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 5 || pc_sim_val == 243)) me1_f_global_v_sph_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 6 || pc_sim_val == 245)) me1_f_global_v_spl_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 7 || pc_sim_val == 247)) me1_f_global_v_qph_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 8 || pc_sim_val == 249)) me1_f_global_v_qpl_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 9 || pc_sim_val == 17)) me1_f_main_v_k_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 20 || pc_sim_val == 188)) me1_f_main_v_ob_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 21 || pc_sim_val == 180 || pc_sim_val == 183)) me1_f_main_v_p_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 22 || pc_sim_val == 125 || pc_sim_val == 178)) me1_f_main_v_cn_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 23 || pc_sim_val == 31 || pc_sim_val == 94 || pc_sim_val == 123 || pc_sim_val == 128 || pc_sim_val == 168 || pc_sim_val == 191 || pc_sim_val == 231)) me1_f_main_v_l_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 41 || pc_sim_val == 57 || pc_sim_val == 67)) me1_f_main_v_kr_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 42 || pc_sim_val == 49)) me1_f_main_v_fim_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 46)) me1_f_main_v_w_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 62)) me1_f_main_v_dx_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 76)) me1_f_main_v_lx_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 81)) me1_f_main_v_hx_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 86 || pc_sim_val == 90)) me1_f_main_v_lm_e_ <= $signed(mem_data_wr);
   if (mem_addr_wr == 943 && mem_wr) me1_f_main_v_q_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 241)) me1_f_main_v_ov_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 253 || pc_sim_val == 256)) me1_f_main_v_ok_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 269 || pc_sim_val == 285 || pc_sim_val == 302 || pc_sim_val == 326)) me1_f_inv_v_w_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 272)) me1_f_inv_v_sg_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 276 || pc_sim_val == 281)) me1_f_inv_v_e_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 286)) me2_f_inv_v_m_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 289 || pc_sim_val == 293 || pc_sim_val == 297 || pc_sim_val == 301 || pc_sim_val == 327)) me2_f_inv_v_x_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 306 || pc_sim_val == 311 || pc_sim_val == 315)) me1_f_inv_v_ex_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 330 || pc_sim_val == 421)) me1_f_ldl_v_bj_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 331 || pc_sim_val == 423)) me1_f_ldl_v_j_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 335 || pc_sim_val == 350 || pc_sim_val == 387 || pc_sim_val == 404)) me2_f_ldl_v_acc_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 337 || pc_sim_val == 352 || pc_sim_val == 389 || pc_sim_val == 406)) me1_f_ldl_v_q_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 360 || pc_sim_val == 366 || pc_sim_val == 533)) me1_f_global_v_PIV_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 370)) me2_f_ldl_v_di_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 377 || pc_sim_val == 415)) me1_f_ldl_v_rb_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 380 || pc_sim_val == 417)) me1_f_ldl_v_r_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 427 || pc_sim_val == 453 || pc_sim_val == 458 || pc_sim_val == 498)) me1_f_resolve_v_rb_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 428 || pc_sim_val == 455 || pc_sim_val == 463)) me1_f_resolve_v_r_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 431 || pc_sim_val == 444 || pc_sim_val == 468 || pc_sim_val == 486)) me2_f_resolve_v_acc_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 433 || pc_sim_val == 446 || pc_sim_val == 475 || pc_sim_val == 492)) me1_f_resolve_v_kk_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 460 || pc_sim_val == 500)) me1_f_resolve_v_q_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 472 || pc_sim_val == 490)) me1_f_resolve_v_kb_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 503)) me1_f_f64_v_l_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 504)) me1_f_f64_v_h_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 510 || pc_sim_val == 525 || pc_sim_val == 529)) me2_f_inteiro_v_x_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 540)) me2_f_calcula_v_mu2_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 538)) me2_f_calcula_v_mu_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 975 && mem_wr) me1_f_calcula_v_k_e_ <= $signed(mem_data_wr);
   if (mem_addr_wr == 977 && mem_wr) me2_f_calcula_v_ip_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 978 && mem_wr) me2_f_calcula_v_mp_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 571)) me2_f_calcula_v_vr_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 979 && mem_wr) me2_f_calcula_v_c0_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 981 && mem_wr) me2_f_calcula_v_t_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 614 || pc_sim_val == 831)) me1_f_calcula_v_fs_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 602)) me2_f_calcula_v_ic_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 984 && mem_wr) me2_f_calcula_v_tsa_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 628)) me2_f_calcula_v_alpha_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 631)) me2_f_calcula_v_beta_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 643 || pc_sim_val == 736)) me1_f_calcula_v_bq_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 644 || pc_sim_val == 738)) me1_f_calcula_v_r_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 646 || pc_sim_val == 732)) me1_f_calcula_v_c_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 652 || pc_sim_val == 697 || pc_sim_val == 719)) me2_f_calcula_v_gm_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 654 || pc_sim_val == 658)) me1_f_calcula_v_jlo_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 661 || pc_sim_val == 665)) me1_f_calcula_v_jhi_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 669 || pc_sim_val == 699 || pc_sim_val == 701 || pc_sim_val == 721)) me1_f_calcula_v_j2_e_ <= $signed(mem_data_wr);
   if (mem_addr_wr == 988 && mem_wr) me1_f_calcula_v_so_e_ <= $signed(mem_data_wr);
   if (mem_wr && (pc_sim_val == 789 || pc_sim_val == 799)) me2_f_calcula_v_sn_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 992 && mem_wr) me2_f_calcula_v_sa_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 993 && mem_wr) me2_f_calcula_v_s00_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 835 || pc_sim_val == 855)) me2_f_calcula_v_s01_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 994 && mem_wr) me2_f_calcula_v_s10_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 837 || pc_sim_val == 873)) me2_f_calcula_v_s11_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_wr && (pc_sim_val == 882)) me2_f_calcula_v_det_e_ <= sm_me2*$pow(2.0,e_me2);
   if (mem_addr_wr == 996 && mem_wr) me2_f_calcula_v_sb_e_ <= sm_me2*$pow(2.0,e_me2);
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

reg [19:0] min [0:909-1];

/* verilator tracing_off */ reg signed [19:0] linetab /* verilator public_flat */ =-1; /* verilator tracing_on */
reg signed [19:0] linetabs=-1;

initial	$readmemb("pc_gamma_sapho_mem.txt",min);

always @ (posedge clk) begin
if (pc_sim_val < 909) linetab <= min[pc_sim_val];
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
