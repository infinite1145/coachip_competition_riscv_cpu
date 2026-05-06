`timescale 1ns / 1ps

`include "ctrl_signal_def.v"
`include "instruction_def.v"

module ControlUnit(
    input rst,
    input clk,

    input zero, // for bne and beq

    // instruction fields
    input [6:0] opcode, 
    input [6:0] Funct7,
    input [2:0] Funct3,

    // control signals
    output reg PCWrite,     // Update the value of Program Counter 
    output reg InsMemRW,    // Read instruction from memory in IM
    output reg IRWrite,     // Update the instruction of IR, from IM,
    output reg RFWrite,     // Write to RF
    output reg DMCtrl,      // 0: Read 1: Write
    output reg ExtSel,      // 0: extend with 0 ; 1:extend with sign    
    
    output reg ALUSrcA,     // 0: ALU A is from RF:rd1      ALUSrcA_A
                            // 1: ALU A is 0                ALUSrcA_sa(invalid)
    
    output reg [1:0] ALUSrcB,   // 0: ALU B is from RF:rd2                              ALUSrcB_B      
                                // 1: ALU B is imm32 extended from imm12 of I-type      ALUSrcB_Imm
                                // 2: ALU B is imm12 of other types : S OR B type       ALUSrcB_Offset
                                // 3: ALU B is the same as the '0' case                 ALUSrcB_else
   
    output reg [1:0] RegSel,    // 0: the address of the reg to be written is from the instruction RD   RegSel_rd
                                // 1: the address is 0                                                  RegSel_rt
                                // 2: the address is 31                                                 RegSel_31
    
    output reg [1:0] NPCOp,     // 0: NPC is PC+4                           NPC_PC
                                // 1: NPC is given by B-type instruction    NPC_Offset12
                                // 2: NPC is given by RF:rd1[31:2](DIV4)    NPC_rs
                                // 3: NPC is given by J-type                NPC_Offset20
    output reg [1:0] WDSel,     // 0: the value to be written to RF is the result from ALU                  WDSel_FromALU
                                // 1: the value to ve written to RF is from MEMORY                          WDSel_FromMEM
                                // 2: the value to ve written to RF is from PC, actually PC+4 (for JALR)    WDSel_FromPC
    output reg [3:0] ALUOp,     // 0:ALUOp_ADD
                                // 1:ALUOp_SUB
                                // 2:ALUOp_AND
                                // 3:ALUOp_OR 
                                // 4:ALUOp_XOR
                                // 7:ALUOp_SRA
                                // 8:ALUOp_SLL
                                // 9:ALUOp_SRL
                                // 10:ALUOp_BR 
        // pipeline-stage instructions from IR
    input  [4:0] rs1,
    input  [4:0] rs2,
    input [31:0] ex_ins,
    input [31:0] mem_ins,
    input [31:0] wb_ins,

    // pipeline control signals
    output reg IF_ID_Flush,
    output reg ID_EX_Flush,

    // forwarding control signals
    output reg [1:0] ForwardA,
    output reg [1:0] ForwardB,
    output reg       ForwardID1,
    output reg       ForwardID2,
    output reg       ForwardStore,

    output reg jump    
);
    parameter   LW_OP   = 16'B1000_0000_0000_0000;
    parameter   SW_OP   = 16'B0100_0000_0000_0000;
    parameter   JAL_OP  = 16'B0010_0000_0000_0000;
    parameter   JALR_OP = 16'B0001_0000_0000_0000;
    parameter   ADD_OP  = 16'B0000_1000_0000_0000;
    parameter   SUB_OP  = 16'B0000_0100_0000_0000;
    parameter   AND_OP  = 16'B0000_0010_0000_0000;
    parameter   OR_OP   = 16'B0000_0001_0000_0000;
    parameter   XOR_OP  = 16'B0000_0000_1000_0000;
    parameter   SLL_OP  = 16'B0000_0000_0100_0000;
    parameter   SRL_OP  = 16'B0000_0000_0010_0000;
    parameter   SRA_OP  = 16'B0000_0000_0001_0000;
    parameter   BEQ_OP  = 16'B0000_0000_0000_1000;
    parameter   BNE_OP  = 16'B0000_0000_0000_0100;
    parameter   ADDI_OP = 16'B0000_0000_0000_0010;
    parameter   ORI_OP  = 16'B0000_0000_0000_0001;
    wire load_use_hazard;
    reg is_R_type;
    reg is_I_type;
    reg is_S_type;
    reg is_B_type;
    reg is_J_type;

    reg is_LW;
    reg is_SW;

    reg is_JAL;
    reg is_JALR;

    reg is_ADD;
    reg is_SUB;
    reg is_AND;
    reg is_OR;
    reg is_XOR;
    reg is_SLL;
    reg is_SRL;
    reg is_SRA;

    reg is_BEQ;
    reg is_BNE;

    reg is_ADDI;
    reg is_ORI;
    //combinational logic to decode instruction 
    always@(*)begin
        is_R_type = (opcode == `INSTR_RTYPE_OP);
        is_I_type = (opcode == `INSTR_ITYPE_OP || opcode == `INSTR_LW_OP || opcode == `INSTR_JALR_OP);
        is_S_type = (opcode == `INSTR_SW_OP);
        is_B_type = (opcode == `INSTR_BTYPE_OP);
        is_J_type = (opcode == `INSTR_JAL_OP);
        
        is_LW     = (opcode == `INSTR_LW_OP);
        is_SW     = (opcode == `INSTR_SW_OP);
        is_JAL    = (opcode == `INSTR_JAL_OP);
        is_JALR   = (opcode == `INSTR_JALR_OP);

        is_ADD    = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_ADD_FUNCT);
        is_SUB    = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_SUB_FUNCT);
        is_AND    = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_AND_FUNCT);
        is_OR     = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_OR_FUNCT);
        is_XOR    = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_XOR_FUNCT);
        is_SLL    = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_SLL_FUNCT);
        is_SRL    = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_SRL_FUNCT);
        is_SRA    = (opcode == `INSTR_RTYPE_OP) && ({Funct7, Funct3} == `INSTR_SRA_FUNCT);

        is_BEQ    = (opcode == `INSTR_BTYPE_OP) && (Funct3 == `INSTR_BEQ_FUNCT);
        is_BNE    = (opcode == `INSTR_BTYPE_OP) && (Funct3 == `INSTR_BNE_FUNCT);

        is_ADDI   = (opcode == `INSTR_ITYPE_OP) && (Funct3 == `INSTR_ADDI_FUNCT);
        is_ORI    = (opcode == `INSTR_ITYPE_OP) && (Funct3 == `INSTR_ORI_FUNCT);
    end
    wire [15:0] ins_table ;
    wire [4 :0] type_table ;
    assign  ins_table =     {   is_LW,  is_SW,  is_JAL, is_JALR,
                                is_ADD, is_SUB, is_AND, is_OR,  
                                is_XOR, is_SLL, is_SRL, is_SRA,
                                is_BEQ, is_BNE, is_ADDI,is_ORI  };
    assign  type_table =    {is_R_type, is_I_type, is_S_type, is_B_type, is_J_type};

    // instruction state
    reg [15:0] ID_EX_INS;
    reg [15:0] EX_MEM_INS; 
    reg [15:0] MEM_WB_INS; 
    // record instruction
    always @ (posedge clk or posedge rst) begin
        if (rst) begin
            ID_EX_INS <= 16'b0;
            EX_MEM_INS <= 16'b0;
            MEM_WB_INS <= 16'b0;
        end
        else begin
            // ID/EX stage
            if (ID_EX_Flush) begin
                ID_EX_INS <= 16'b0;     // bubble / NOP
            end
            else begin
                ID_EX_INS <= ins_table;
            end
            // EX/MEM stage
            EX_MEM_INS <= ID_EX_INS;

            // MEM/WB stage
            MEM_WB_INS <= EX_MEM_INS;
        end
    end 
    // record type 
    reg [4:0] ID_EX_TYPE; 
    reg [4:0] EX_MEM_TYPE; 
    reg [4:0] MEM_WB_TYPE; 
    always @ (posedge clk or posedge rst) begin
        if (rst) begin
            ID_EX_TYPE <= 5'b0;
            EX_MEM_TYPE <= 5'b0;
            MEM_WB_TYPE <= 5'b0;
        end
        else begin
            if (ID_EX_Flush) begin
                ID_EX_TYPE <= 5'b0;
            end
            else begin
                ID_EX_TYPE <= type_table;
            end

            EX_MEM_TYPE <= ID_EX_TYPE;
            MEM_WB_TYPE <= EX_MEM_TYPE;
        end
    end
    
    /* 
    COMBINATIONAL LOGICAL BLOCK
    control signal generation
    ALUOp    ：EX 阶段使用
    ALUSrcA  ：EX 阶段使用
    ALUSrcB  ：EX 阶段使用
    ExtSel   ：EX 阶段使用 (const)
    NPCOp    ：EX 阶段使用

    DMCtrl   ：MEM 阶段使用

    RFWrite  ：WB 阶段使用
    WDSel    ：WB 阶段使用
    RegSel   ：WB 阶段使用
    */
    always @(*)begin
        //  pipeline flush and stall coantrol signals, to be used in IR.v
        //  TODO: modify the value of these control signals when implementing pipeline flush and stall
        PCWrite     = 1 ; // always update PC, but the source of NPC is decided by NPCOp
        IRWrite     = 1 ; // always update IR, but the source of instruction is decided by InsMemRW
        IF_ID_Flush = 0 ; // default 0,
        ID_EX_Flush = 0 ; // default 0,
        
        jump        = 0 ;
        // constants for control signals, for pipeline architectural design
        // will be modified when implementing pipeline flush and stall
        InsMemRW    = 1             ; // always read instruction from IM
        RFWrite     = 1             ; // always write to RF, but the value to be written is decided by WDSel and the reg to be written is decided by RegSel
        ExtSel      = `ExtSel_SIGNED; // always sign extend immediate number
        
        // variant control signals, to be decided by instruction type and funct fields
        
        // for EX stage cotrol signals
        case (ID_EX_INS)
            LW_OP , SW_OP : begin 
                ALUSrcA = `ALUSrcA_A; 
                ALUSrcB = `ALUSrcB_Offset;
                ALUOp   = `ALUOp_ADD;
                
                NPCOp   = `NPC_PC;
            end
            /////
            JAL_OP : begin // anyway JAL doesnot rely on ALU
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_Imm;
                ALUOp   = `ALUOp_ADD;
                jump    = 1;
                NPCOp   = `NPC_Offset20;
                InsMemRW= 0;
                IF_ID_Flush = 1 ; 
                ID_EX_Flush = 1 ; 
            end
            /////
            JALR_OP : begin // JALR does not rely on ALU
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_Imm;
                ALUOp   = `ALUOp_ADD;
                jump    = 1;
                NPCOp   = `NPC_rs;
                InsMemRW= 0;
                IF_ID_Flush = 1 ; 
                ID_EX_Flush = 1 ;
            end
            /////
            ADD_OP , SUB_OP , AND_OP , OR_OP , 
            XOR_OP , SLL_OP , SRL_OP , SRA_OP : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_B;
                case (ID_EX_INS)
                    ADD_OP : ALUOp = `ALUOp_ADD;
                    SUB_OP : ALUOp = `ALUOp_SUB;
                    AND_OP : ALUOp = `ALUOp_AND;
                    OR_OP  : ALUOp = `ALUOp_OR;
                    XOR_OP : ALUOp = `ALUOp_XOR;
                    SLL_OP : ALUOp = `ALUOp_SLL;
                    SRL_OP : ALUOp = `ALUOp_SRL;
                    SRA_OP : ALUOp = `ALUOp_SRA;
                endcase

                NPCOp   = `NPC_PC;
            end
            //////
            BEQ_OP : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_B;
                ALUOp   = `ALUOp_ADD; // not used , add by default
                jump    = zero ? 1 : 0;
                NPCOp   = zero ? `NPC_Offset12 : `NPC_PC; 
                InsMemRW= zero ? 0 : 1;
                IF_ID_Flush = zero ? 1 : 0; 
                ID_EX_Flush = zero ? 1 : 0;
            end
            //////
            BNE_OP : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_B;
                ALUOp   = `ALUOp_ADD; // not used , add by default
                jump    = zero ? 0 : 1;
                NPCOp   = zero ? `NPC_PC : `NPC_Offset12;
                InsMemRW= zero ? 1 : 0;
                IF_ID_Flush = zero ? 0 : 1; 
                ID_EX_Flush = zero ? 0 : 1;
            end
            //////
            ADDI_OP , ORI_OP : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_Imm;
                case (ID_EX_INS[1:0])
                    2'b10   : ALUOp = `ALUOp_ADD;
                    2'b01   : ALUOp = `ALUOp_OR;
                    default : ALUOp = `ALUOp_ADD; // not used, add by default
                endcase

                NPCOp   = `NPC_PC;
            end
            default : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_B;
                ALUOp   = `ALUOp_ADD;

                NPCOp   = `NPC_PC;
            end
                
        endcase
        // for MEM stage control signals
        case (EX_MEM_INS)
            LW_OP : DMCtrl = `DMCtrl_RD;
            SW_OP : DMCtrl = `DMCtrl_WR;
            default : DMCtrl = `DMCtrl_RD; // not used, set to read by default
        endcase

        // for WB stage control signals
        case (MEM_WB_INS)
            LW_OP : begin
                WDSel = `WDSel_FromMEM;
                RegSel = `RegSel_rd;
            end
            SW_OP : begin
                RFWrite = 0 ;
                WDSel = `WDSel_FromMEM;
                RegSel = `RegSel_rt;
            end
            JAL_OP, JALR_OP : begin
                WDSel = `WDSel_FromPC;
                RegSel = `RegSel_rd;
            end
            ADD_OP , SUB_OP , AND_OP , OR_OP , 
            XOR_OP , SLL_OP , SRL_OP , SRA_OP : begin
                WDSel = `WDSel_FromALU;
                RegSel = `RegSel_rd;
            end
            BNE_OP ,  BEQ_OP : begin
                RFWrite = 0 ;
                WDSel = `WDSel_FromALU;
                RegSel = `RegSel_rd;
            end
            ADDI_OP , ORI_OP : begin
                WDSel = `WDSel_FromALU;
                RegSel = `RegSel_rd;
            end
            default : begin
                WDSel = `WDSel_FromALU; // not used, set to ALU by default
                RegSel = `RegSel_rd; // not used, set to rd by default
            end
        endcase
        // =====================================================
        // Load-use stall control
        // =====================================================
        if (load_use_hazard) begin
            PCWrite     = 1'b0;   // freeze PC
            IRWrite     = 1'b0;   // freeze IF/ID instruction
            IF_ID_Flush = 1'b0;   // do not flush ID instruction, keep it
            ID_EX_Flush = 1'b1;   // insert bubble into EX stage
        end  
    end
////////// FORWARDING LOGIC

localparam [1:0] FWD_NONE = 2'b00;
localparam [1:0] FWD_WB   = 2'b01;
localparam [1:0] FWD_MEM  = 2'b10;

// =====================================================
// Register fields
// =====================================================

// ID stage source registers
// These are the current decoded instruction fields from out_ins.
// If ControlUnit does not have id_rs1/id_rs2 ports,
// add input [4:0] id_rs1, id_rs2 and connect them to top-level rs1/rs2.
wire [4:0] id_rs1 = rs1;
wire [4:0] id_rs2 = rs2;

// EX stage source registers
wire [4:0] ex_rs1 = ex_ins[19:15];
wire [4:0] ex_rs2 = ex_ins[24:20];
wire [4:0] ex_rd  = ex_ins[11:7];

// MEM/WB destination registers
wire [4:0] mem_rd = mem_ins[11:7];
wire [4:0] mem_rs2 = mem_ins[24:20];
wire [4:0] wb_rd  = wb_ins[11:7];


// =====================================================
// Instruction masks
// =====================================================

wire ex_is_rtype;
wire ex_is_itype_alu;
wire ex_is_lw;
wire ex_is_sw;
wire ex_is_branch;
wire ex_is_jalr;

assign ex_is_rtype =
    |(ID_EX_INS & (ADD_OP | SUB_OP | AND_OP | OR_OP |
                   XOR_OP | SLL_OP | SRL_OP | SRA_OP));

assign ex_is_itype_alu =
    |(ID_EX_INS & (ADDI_OP | ORI_OP));

assign ex_is_lw     = |(ID_EX_INS & LW_OP);
assign ex_is_sw     = |(ID_EX_INS & SW_OP);
assign ex_is_branch = |(ID_EX_INS & (BEQ_OP | BNE_OP));
assign ex_is_jalr   = |(ID_EX_INS & JALR_OP);


// EX stage source usage
wire ex_use_rs1;
wire ex_use_rs2;

assign ex_use_rs1 =
    ex_is_rtype |
    ex_is_itype_alu |
    ex_is_lw |
    ex_is_sw |
    ex_is_branch |
    ex_is_jalr;

assign ex_use_rs2 =
    ex_is_rtype |
    ex_is_sw |
    ex_is_branch;


// =====================================================
// ID stage source usage
// =====================================================
//
// ID stage instruction is represented by ins_table / current decode.
// For your supported instructions:
//
// use rs1:
//   R-type, addi, ori, lw, sw, beq, bne, jalr
//
// use rs2:
//   R-type, sw, beq, bne
//
// jal does not use rs1/rs2.

wire id_is_rtype;
wire id_is_itype_alu;
wire id_is_lw;
wire id_is_sw;
wire id_is_branch;
wire id_is_jalr;

assign id_is_rtype =
    |(ins_table & (ADD_OP | SUB_OP | AND_OP | OR_OP |
                   XOR_OP | SLL_OP | SRL_OP | SRA_OP));

assign id_is_itype_alu =
    |(ins_table & (ADDI_OP | ORI_OP));

assign id_is_lw     = |(ins_table & LW_OP);
assign id_is_sw     = |(ins_table & SW_OP);
assign id_is_branch = |(ins_table & (BEQ_OP | BNE_OP));
assign id_is_jalr   = |(ins_table & JALR_OP);

wire id_use_rs1;
wire id_use_rs2;

assign id_use_rs1 =
    id_is_rtype |
    id_is_itype_alu |
    id_is_lw |
    id_is_sw |
    id_is_branch |
    id_is_jalr;

assign id_use_rs2 =
    id_is_rtype |
    id_is_sw |
    id_is_branch;


// =====================================================
// MEM stage write-back property
// =====================================================

wire mem_is_rtype;
wire mem_is_itype_alu;
wire mem_is_lw;
wire mem_is_jal;
wire mem_is_jalr;

assign mem_is_rtype =
    |(EX_MEM_INS & (ADD_OP | SUB_OP | AND_OP | OR_OP |
                    XOR_OP | SLL_OP | SRL_OP | SRA_OP));

assign mem_is_itype_alu =
    |(EX_MEM_INS & (ADDI_OP | ORI_OP));

assign mem_is_lw   = |(EX_MEM_INS & LW_OP);
assign mem_is_jal  = |(EX_MEM_INS & JAL_OP);
assign mem_is_jalr = |(EX_MEM_INS & JALR_OP);

wire mem_reg_write;

assign mem_reg_write =
    mem_is_rtype |
    mem_is_itype_alu |
    mem_is_lw |
    mem_is_jal |
    mem_is_jalr;

// For simple implementation, do not forward MEM-stage lw data to EX.
// lw-use hazard should be solved by stall.
wire mem_can_forward;
assign mem_can_forward = mem_reg_write && !mem_is_lw;


// =====================================================
// WB stage write-back property
// =====================================================

wire wb_is_rtype;
wire wb_is_itype_alu;
wire wb_is_lw;
wire wb_is_jal;
wire wb_is_jalr;

assign wb_is_rtype =
    |(MEM_WB_INS & (ADD_OP | SUB_OP | AND_OP | OR_OP |
                    XOR_OP | SLL_OP | SRL_OP | SRA_OP));

assign wb_is_itype_alu =
    |(MEM_WB_INS & (ADDI_OP | ORI_OP));

assign wb_is_lw   = |(MEM_WB_INS & LW_OP);
assign wb_is_jal  = |(MEM_WB_INS & JAL_OP);
assign wb_is_jalr = |(MEM_WB_INS & JALR_OP);

wire wb_reg_write;

assign wb_reg_write =
    wb_is_rtype |
    wb_is_itype_alu |
    wb_is_lw |
    wb_is_jal |
    wb_is_jalr;


// =====================================================
// Load-use hazard detection
//
// Detect:
//     EX stage instruction is lw
// and ID stage instruction uses lw.rd as rs1 or rs2
//
// Behavior:
//     PCWrite     = 0
//     IRWrite     = 0
//     ID_EX_Flush = 1
// =====================================================

// -----------------------------------------------------
// ID stage instruction usage
// These use current ID-stage decoded one-hot ins_table.
// -----------------------------------------------------



// -----------------------------------------------------
// EX stage is lw?
// You already have ex_is_lw in forwarding logic.
// If already defined, do not repeat this line.
// -----------------------------------------------------

wire ex_stage_is_lw;

assign ex_stage_is_lw = |(ID_EX_INS & LW_OP);


// -----------------------------------------------------
// Final load-use hazard signal
// -----------------------------------------------------



assign load_use_hazard =
    ex_stage_is_lw &&
    (ex_rd != 5'd0) &&
    (
        (id_use_rs1 && (ex_rd == id_rs1)) ||
        (id_use_rs2 && (ex_rd == id_rs2))
    );

// =====================================================
// Forwarding control generation
// =====================================================

always @(*) begin
    ForwardA     = FWD_NONE;
    ForwardB     = FWD_NONE;
    ForwardStore = 1'b0;

    ForwardID1   = 1'b0;
    ForwardID2   = 1'b0;

    // =================================================
    // EX-stage ForwardA
    // MEM has higher priority than WB
    // =================================================
    if (ex_use_rs1) begin
        if (mem_can_forward &&
            (mem_rd != 5'd0) &&
            (mem_rd == ex_rs1)) begin
            ForwardA = FWD_MEM;
        end
        else if (wb_reg_write &&
                 (wb_rd != 5'd0) &&
                 (wb_rd == ex_rs1)) begin
            ForwardA = FWD_WB;
        end
    end

    // =================================================
    // EX-stage ForwardB
    // MEM has higher priority than WB
    // =================================================
    if (ex_use_rs2) begin
        if (mem_can_forward &&
            (mem_rd != 5'd0) &&
            (mem_rd == ex_rs2)) begin
            ForwardB = FWD_MEM;
        end
        else if (wb_reg_write &&
                 (wb_rd != 5'd0) &&
                 (wb_rd == ex_rs2)) begin
            ForwardB = FWD_WB;
        end
    end

    // =================================================
    // WB -> ID bypass
    //
    // If WB stage is writing a register that ID stage is
    // reading in the same cycle, ID should read WD directly.
    // =================================================
    if (id_use_rs1 &&
        wb_reg_write &&
        (wb_rd != 5'd0) &&
        (wb_rd == id_rs1)) begin
        ForwardID1 = 1'b1;
    end

    if (id_use_rs2 &&
        wb_reg_write &&
        (wb_rd != 5'd0) &&
        (wb_rd == id_rs2)) begin
        ForwardID2 = 1'b1;
    end

    // =================================================
    // Store data forwarding
    //
    // MEM-stage sw may need write data from WB stage.
    // This only handles WB -> MEM store-data bypass.
    // =================================================
    if ((EX_MEM_INS & SW_OP) &&
        wb_reg_write &&
        (wb_rd != 5'd0) &&
        (wb_rd == mem_rs2)) begin
        ForwardStore = 1'b1;
    end
end
endmodule