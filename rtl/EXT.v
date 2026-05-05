`include "ctrl_signal_def.v"
module EXT(imm_in,ExtSel, imm_out, EX_imm_in);
    input [11:0]      imm_in;//deprecated
    input             ExtSel;
    output reg[31:0]  imm_out;
    input [11:0]      EX_imm_in;

    always@(EX_imm_in or ExtSel) begin
        case(ExtSel)
            //`ExtSel_ZERO   : imm_out = {20'b0, imm_in[11:0]};
            //`ExtSel_SIGNED : imm_out = {imm_in[11] ? 20'hffffff : 20'h000000, imm_in[11:0]};
            `ExtSel_ZERO   : imm_out = {20'b0, EX_imm_in[11:0]};
            `ExtSel_SIGNED : imm_out = {EX_imm_in[11] ? 20'hfffff : 20'h00000, EX_imm_in[11:0]};
            default        : imm_out = 32'b0;
        endcase
    end
endmodule