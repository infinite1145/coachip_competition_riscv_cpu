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
`include "ctrl_signal_def.v"
module IR(in_ins, clk, IRWrite, out_ins);
    input               clk, IRWrite;    // 时钟、IR写使能信号
    input  [31:0]        in_ins;         // 输入指令
    output reg [31:0]    out_ins;        // 输出指令

    always @(posedge clk) begin          // 时钟上升沿触发
        if (IRWrite) begin              // 写使能有效时
            out_ins <= in_ins;          // 锁存输入指令
        end
    end
endmodule
