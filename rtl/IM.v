`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2024/10/26 09:28:20
// Design Name:
// Module Name: IM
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
/*
`include "ctrl_signal_def.v"
module IM(InsMemRW, addr,Ins);
    input        InsMemRW;
    input  [11:2] addr;
    output reg [31:0] Ins;
    reg [31:0] memory[0:1023];

    always @(addr or InsMemRW) begin
        if (InsMemRW) begin
            Ins <= memory[addr];
        end
    end
endmodule
*/


`include "ctrl_signal_def.v"
module IM(clk, InsMemRW, addr,Ins);
    input        clk ;
    input        InsMemRW;
    input  [11:2] addr;
    output reg [31:0] Ins;
    reg [31:0] memory[0:1023];
    localparam [31:0] NOP = 32'h00000013;    
    always @(posedge clk) begin
        if (InsMemRW) begin
            Ins <= memory[addr];
        end
        else begin
            Ins <= NOP;
        end

    end
endmodule