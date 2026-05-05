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
    output reg [3:0] ALUOp      // 0:ALUOp_ADD
                                // 1:ALUOp_SUB
                                // 2:ALUOp_AND
                                // 3:ALUOp_OR 
                                // 4:ALUOp_XOR
                                // 7:ALUOp_SRA
                                // 8:ALUOp_SLL
                                // 9:ALUOp_SRL
                                // 10:ALUOp_BR 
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
    reg is_R_type;
    reg is_I_type;
    reg is_S_type;
    reg is_B_type;
    reg is_J_type;

    reg is_LW;
    reg is_SW;

    reg is_jal;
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
    always @ (posedge clk or negedge rst) begin
        if (rst) begin
            ID_EX_INS <= 16'b0;
            EX_MEM_INS <= 16'b0;
            MEM_WB_INS <= 16'b0;
        end
        else begin
            ID_EX_INS <= ins_table; 
            EX_MEM_INS <= ID_EX_INS; 
            MEM_WB_INS <= EX_MEM_INS; 
        end
    end 
    // record type 
    reg [4:0] ID_EX_TYPE; 
    reg [4:0] EX_MEM_TYPE; 
    reg [4:0] MEM_WB_TYPE; 
    always @ (posedge clk or negedge rst) begin
        if (rst) begin
            ID_EX_TYPE <= 5'b0;
            EX_MEM_TYPE <= 5'b0;
            MEM_WB_TYPE <= 5'b0;
        end
        else begin
            ID_EX_TYPE <= type_table; 
            EX_MEM_TYPE <= ID_EX_TYPE; 
            MEM_WB_TYPE <= EX_MEM_TYPE; 
        end
    end
    
    /* control signal generation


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
        
        // constants for control signals, for pipeline architectural design
        // will be modified when implementing pipeline flush and stall
        InsMemRW    = 1             ; // always read instruction from IM
        RFWrite     = 1             ; // always write to RF, but the value to be written is decided by WDSel and the reg to be written is decided by RegSel
        ExtSel      = `ExtSel_SIGNED; // always sign extend immediate number
        
        // variant control signals, to be decided by instruction type and funct fields
        
        // for EX stage cotrol signals
        case (ID_EX_INS)
            LW_OP || SW_OP : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_Imm;
                ALUOp   = `ALUOp_ADD;
                
                NPCOp   = `NPC_PC;
            end
            /////
            JAL_OP : begin // anyway JAL doesnot rely on ALU
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_Imm;
                ALUOp   = `ALUOp_ADD;

                NPCOp   = `NPC_Offset20;
            end
            /////
            JALR_OP : begin // JALR does not rely on ALU
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_Imm;
                ALUOp   = `ALUOp_ADD;

                NPCOp   = `NPC_rs;
            end
            /////
            is_ADD || is_SUB || is_AND || is_OR || 
            is_XOR || is_SLL || is_SRL || is_SRA : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_B;
                case (ID_EX_INS)
                    is_ADD : ALUOp = `ALUOp_ADD;
                    is_SUB : ALUOp = `ALUOp_SUB;
                    is_AND : ALUOp = `ALUOp_AND;
                    is_OR  : ALUOp = `ALUOp_OR;
                    is_XOR : ALUOp = `ALUOp_XOR;
                    is_SLL : ALUOp = `ALUOp_SLL;
                    is_SRL : ALUOp = `ALUOp_SRL;
                    is_SRA : ALUOp = `ALUOp_SRA;
                endcase

                NPCOp   = `NPC_PC;
            end
            //////
            is_BEQ : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_B;
                ALUOp   = `ALUOp_ADD; // not used , add by default

                NPCOp   = zero ? `NPC_Offset12 : `NPC_PC; 
            end
            //////
            is_BNE : begin
                ALUSrcA = `ALUSrcA_A;
                ALUSrcB = `ALUSrcB_B;
                ALUOp   = `ALUOp_ADD; // not used , add by default

                NPCOp   = zero ? `NPC_PC : `NPC_Offset12;
            end
            //////
            is_ADDI || is_ORI : begin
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
                RegSel = `RegSel_rt;
            end
            JAL_OP, JALR_OP : begin
                WDSel = `WDSel_FromPC;
                RegSel = `RegSel_31;
            end
            is_ADD || is_SUB || is_AND || is_OR || 
            is_XOR || is_SLL || is_SRL || is_SRA : begin
                WDSel = `WDSel_FromALU;
                RegSel = `RegSel_rd;
            end
            is_ADDI || is_ORI : begin
                WDSel = `WDSel_FromALU;
                RegSel = `RegSel_rt;
            end
            default : begin
                WDSel = `WDSel_FromALU; // not used, set to ALU by default
                RegSel = `RegSel_rd; // not used, set to rd by default
            end
        endcase
    end
    

endmodule