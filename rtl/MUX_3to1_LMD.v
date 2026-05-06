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
module MUX_3to1_LMD(X,Y,Z,control,out,clk);
    input clk ;
    input [31:0] X;
    input [31:0] Y;
    input [31:2] Z;
    input [1:0] control;
    output reg[31:0] out;

    reg [31:0] reg_X; // result from alu need 1 more pipe
    always @(posedge clk) begin
        reg_X <= X;
    end
    reg [31:0] reg_1_Z, reg_2_Z;
    always @(posedge clk ) begin
        reg_1_Z <=Z;
        reg_2_Z <= reg_1_Z;
    end
    always @ (X or Y or Z or control) begin
        case(control)
            `WDSel_FromALU : out = reg_X;
            `WDSel_FromMEM : out = Y;
            `WDSel_FromPC  : out = reg_2_Z;
            `WDSel_Else    : out = 0;
        endcase
    end
endmodule