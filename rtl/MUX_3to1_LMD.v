`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2024/11/25 09:52:17
// Design Name: 
// Module Name: MUX_3to1_LMD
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
`include "ctrl_signal_def.v"
module MUX_3to1_LMD(X,Y,Z,control,out);
    input [31:0] X;
    input [31:0] Y;
    input [31:2] Z;
    input [1:0] control;
    output reg[31:0] out;

    always @ (X or Y or Z or control) begin
        case(control)
            `WDSel_FromALU : out = X;
            `WDSel_FromMEM : out = Y;
            `WDSel_FromPC  : out = Z;
            `WDSel_Else    : out = 0;
        endcase
    end
endmodule