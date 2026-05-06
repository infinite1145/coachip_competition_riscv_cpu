`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
//
// Create Date: 2024/11/22 13:30:25
// Design Name: 
// Module Name: riscv
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module riscv(clk, rst);
    input clk, rst;

//comtrol signals
    // 1-bit control signals
    wire RFWrite, DMCtrl, PCWrite, IRWrite, InsMemRW, ExtSel, zero, ALUSrcA;
    // 2-bit control signals
    wire [1:0] ALUSrcB, WDSel, RegSel, NPCOp;
    // 4-bit control signal
    wire [3:0] ALUOp;  
    //added for pipeline control
    wire IF_ID_Flush, ID_EX_Flush;  // Flush signals for pipeline control
    wire [1:0]ForwardA, ForwardB;        // Forwarding control signals for hazard resolution
    wire      ForwardID1,ForwardID2;
    wire      ForwardStore;             // Forwarding control signal for store instructions
    wire      jump;
//wires for datapath 
     
    wire [6:0] opcode;
    wire [2:0] Funct3;
    wire [6:0] Funct7;

    wire [31:0] PC, NPC;    // Program Counter and Next Program Counter
    wire [31:0] PCA4;       // PC + 4

    wire [31:0] in_ins;     // Instruction from IM
    wire [31:0] out_ins, ex_ins, mem_ins, wb_ins;     // Instructions in different pipeline stages

    wire [31:0] RD, DR_out; // Data read from DM and output of DR register
    //data from instruction fields
    wire [4 :0] rs1, rs2, rd;   // Register pointers
    wire [11:0] Imm12, Offset;  // Immediate values
    wire [20:1] Offset20;       // Immediate for JAL

    wire [4:0]  WR;
    wire [31:0] WD;             // Write Data
    wire [31:0] RD1, RD2;       // Data read from RF
    wire [31:0] RD1_r, RD2_r;   // Data read from RF after being latched by Flopr
    wire [31:0] A, B, ALU_result, ALU_result_r;     // ALU inputs, output and latched output
    wire [31:0] PC_ex, PC_wb;
    //  EX stage data
    wire [11:0] EX_Imm12; // Immediate for EX stage
    wire [19:0] EX_Offset20; // Immediate for EX stage
    wire [11:0] EX_Offset12;   // Offset for EX stage
    wire [4:0]  EX_rs1, EX_rs2; // Register pointers for EX stage
    wire [31:0] Imm32; // Extended immediate for EX stage
    // MEM stage data

    // WB stage data
    wire [4:0]  WB_rd; // Destination register for WB stage
    // data from pipeline

// Decode instruction fields
    assign opcode = out_ins[6:0];
    assign Funct3 = out_ins[14:12];
    assign Funct7 = out_ins[31:25];
    assign rs1    = out_ins[19:15];
    assign rs2    = out_ins[24:20];
    assign rd     = out_ins[11:7];
    assign Imm12 = out_ins[31:20]; // Immediate for ADDI , ORI, LW 
    assign Offset20 = {out_ins[31], out_ins[19:12], out_ins[20], out_ins[30:21]}; // Immediate for JAL
    assign Offset   = (opcode == `INSTR_BTYPE_OP) ? {out_ins[31], out_ins[7], out_ins[30:25], out_ins[11:8]} : // Immediate for BEQ, BNE
                     (opcode == `INSTR_SW_OP)    ? {out_ins[31:25], out_ins[11:7]} : // Immediate for SW
                     Imm12; // Default Immediate for I-type instructions, actually only used for ADDI, ORI, LW and will not be used in this case for mux will not choose it
// EX DATA
    assign EX_Imm12 = ex_ins[31:20];
    assign EX_Offset20 = {ex_ins[31], ex_ins[19:12], ex_ins[20], ex_ins[30:21]};;
    assign EX_Offset12 =(ex_ins[6:0] == `INSTR_BTYPE_OP) ? {ex_ins[31], ex_ins[7], ex_ins[30:25], ex_ins[11:8]} : // Immediate for BEQ, BNE
                        (ex_ins[6:0] == `INSTR_SW_OP)    ? {ex_ins[31:25], ex_ins[11:7]} : // Immediate for SW
                        EX_Imm12;  
    assign EX_rs1 = ex_ins[19:15];
    assign EX_rs2 = ex_ins[24:20];
// MEM DATA

// WB DATA
    assign WB_rd = wb_ins[11:7];
////////////////////////////////////////////////////////////////////////////////

    ControlUnit u_ControlUnit(
        .clk(clk), .rst(rst),  
        .opcode(opcode), .Funct7(Funct7), .Funct3(Funct3),
        .zero(zero),
        .RFWrite(RFWrite),  .DMCtrl(DMCtrl), 
        .PCWrite(PCWrite),  .NPCOp(NPCOp),
        .IRWrite(IRWrite),  .InsMemRW(InsMemRW),
        .ExtSel(ExtSel),    .ALUOp(ALUOp),          
        .ALUSrcA(ALUSrcA),  .ALUSrcB(ALUSrcB), 
        .WDSel(WDSel),      .RegSel(RegSel),
        .ex_ins(ex_ins),    .mem_ins(mem_ins),              .wb_ins(wb_ins),
        .ForwardA(ForwardA),        .ForwardB(ForwardB),    .ForwardStore(ForwardStore),
        .ForwardID1(ForwardID1),    .ForwardID2(ForwardID2),
        .IF_ID_Flush(IF_ID_Flush),  .ID_EX_Flush(ID_EX_Flush),
        .rs1(rs1),                  .rs2(rs2),
        .jump(jump)
    );

    // PC实例化
    PC U_PC (
        .clk(clk), .rst(rst), .PCWrite(PCWrite), .NPC(NPC), .PC(PC)
    );

    // NPC实例化
    NPC U_NPC (
        .PC(PC), 
        .NPCOp(NPCOp), 
        .Offset12(Offset),      // B-type offset format and JALR offset format
        .Offset20(Offset20),    // JAL ins offset format
        .rs(RD1[31:2]),         // For JALR, NPC is given by RF:rd1[31:2](DIV4)
        .PCA4(PCA4), .NPC(NPC),
        .EX_Offset12(EX_Offset12), // Offset for EX stage, B-type offset format and JALR offset format
        .EX_Offset20(EX_Offset20), // Offset for EX stage, JAL ins offset format
        .jump(jump),
        .PC_ex(PC_ex),
        .ForwardA(ForwardA),
        .Mem_data(ALU_result_r)
    );

    // IM实例化
    IM U_IM (
        .clk(clk),
        .addr(PC[11:2]), .Ins(in_ins), .InsMemRW(InsMemRW)
    );

    // IR实例化
    IR U_IR (
        .clk(clk), .rst(rst), 
        .IRWrite(IRWrite),
        .IF_ID_Flush(IF_ID_Flush), .ID_EX_Flush(ID_EX_Flush),
        //.IF_ID_Flush(0), .ID_EX_Flush(0), // for now, we will not use flush signals, set them to 0
        .in_ins(in_ins), 
        .out_ins(out_ins), .ex_ins(ex_ins), .mem_ins(mem_ins), .wb_ins(wb_ins), 
        .PC_in(PC), .PC_ex_out(PC_ex), .PC_wb_out(PC_wb)
    );

    // RF实例化
    RF U_RF (
        .clk(clk),
        .RR1(rs1),  .RR2(rs2),   // work ar ID stage // deprecated
        .RD1(RD1),  .RD2(RD2),   // work at ID stage
        .RFWrite(RFWrite),      // work at WB stage
        .WR(WR),    .WD(WD),      // work at WB stage
        .ForwardID1(ForwardID1),
        .ForwardID2(ForwardID2)
        //.ForwardStore(ForwardStore) 

    );

    // MUX_3to1实例化
    MUX_3to1 U_MUX_3to1 (
        .X(rd), 
        .Y(5'd0), 
        .Z(5'd31),
        .control(RegSel), 
        .out(WR),
        .WB_X(WB_rd) // the value of rd in WB stage, used for hazard detection in ControlUnit.v
    );

    // MUX_3to1_LMD实例化
    MUX_3to1_LMD U_MUX_3to1_LMD (
        .clk(clk),
        .X(ALU_result_r), 
        .Y(DR_out),
        .Z(PCA4[31:2]),// modified for bit width mismatch
        .control(WDSel), 
        .out(WD)
    );


    // Flopr A实例化
    Flopr U_A (
        .clk(clk), .rst(rst), .in_data(RD1), .out_data(RD1_r)
    );

    // Flopr B实例化
    Flopr U_B (
        .clk(clk), .rst(rst), .in_data(RD2), .out_data(RD2_r)
    );

    // EXT实例化
    EXT U_EXT (

        .imm_in(Imm12), //deprecated,
        .ExtSel(ExtSel), .imm_out(Imm32), .EX_imm_in(EX_Imm12)
    );

    // MUX_2to1_A实例化
    MUX_2to1_A U_MUX_2to1_A (
        .X(RD1_r),  // for all instructions
        .Y(5'h0),  // not used
        .control(ALUSrcA), .out(A),
        // forwarding inputs
        .ForwardA(ForwardA), 
        .MEM_forward_data(ALU_result_r), 
        .WB_forward_data(WD)
    );

    // MUX_3to1_B 实例化
    MUX_3to1_B U_MUX_3to1_B (
        .X(RD2_r), // for R-type instructions
        .Y(Imm32), // for I-type instructions (ADDI, ORI, LW) 
        .Z(EX_Offset12),// for S-type (SW) and B-type (BEQ, BNE) instructions
        .control(ALUSrcB), .out(B),
        // forwarding inputs
        .ForwardB(ForwardB),
        .MEM_forward_data(ALU_result_r),
        .WB_forward_data(WD)
    );

    // ALU 实例化
    ALU U_ALU (
        .A(A), .B(B), .ALUOp(ALUOp), .ALU_result(ALU_result), .zero(zero)
    );

    // Flopr ALU输出寄存器 实例化
    Flopr U_ALUOut (
        .clk(clk), .rst(rst), .in_data(ALU_result), .out_data(ALU_result_r)
    );

    // DM 数据存储器 实例化
    DM U_DM (
        .Addr(ALU_result_r[11:2]), .WD(RD2_r), .DMCtrl(DMCtrl), .clk(clk), .RD(RD),
        .Write_Back_WD(WD), .ForwardStore(ForwardStore)
    );

    //// Flopr DR寄存器 实例化（已注释，改用直接赋值）
    //Flopr U_DR (
    //    .clk(clk), .rst(rst), .in_data(RD), .out_data(DR_out)
    //);

    assign DR_out = RD;

endmodule
