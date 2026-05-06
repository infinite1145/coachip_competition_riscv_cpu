`include "ctrl_signal_def.v"
`include "instruction_def.v"
module NPC(NPCOp,Offset12,Offset20,PC,rs,PCA4,NPC,EX_Offset12, EX_Offset20, jump, PC_ex,ForwardA,Mem_data);
    input [1:0] NPCOp;
    input [31:0] PC;        // current PC\
    input [31:2] rs;        // For JALR, NPC is given by RF:rd1[31:2](DIV4),
    output reg [31:0] PCA4;
    output reg [31:0] NPC;
    // deprecated, replaced by pipeline register ex_ins
    input [12:1] Offset12;  // B-type offset format and JALR offset format
    input [20:1] Offset20;  // JAL ins offset format
    // newly declared input, to be used in pipeline
    input [12:1] EX_Offset12; // Offset for EX stage, which is the output of the ImmGen module in EX stage and has been processed by EXT
    input [20:1] EX_Offset20; // Offset for EX stage, which is the output of the ImmGen module in EX stage and has been processed by EXT
    input jump;
    input [31:0]    PC_ex;
    input [1:0]     ForwardA;
    input [31:0]    Mem_data;

    wire signed [12:0] Offset13;
    wire signed [20:0] Offset21;
    wire signed [31:0] rs_target;
    assign Offset13 = $signed({EX_Offset12[12:1],1'b0});
    assign Offset21 = $signed({EX_Offset20[20:1],1'b0});
    assign rs_target = (ForwardA == 2'b10 ? Mem_data : rs);

    always@(*) begin
        case(NPCOp)
            `NPC_PC        : NPC = PC + 4;
            `NPC_Offset12  : NPC = $signed({1'b0,PC_ex}) + $signed(Offset13); // B-type, the offset is in B-type format and the base address is PC
            `NPC_rs        : NPC = $signed({1'b0,rs_target}) + $signed(Offset13); // JALR, the offset is also in B-type format, but the base address is given by rs instead of PC
            `NPC_Offset20  : NPC = $signed({1'b0,PC_ex}) + $signed(Offset21); // JAL
        endcase
        PCA4=PC_ex+4;
    end
endmodule