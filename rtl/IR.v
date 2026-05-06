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
*/

module IR(
    input              clk,
    input              rst,

    // IF/ID 写使能
    // 正常流水时为 1
    // stall 时为 0，保持 ID 阶段指令不变
    input              IRWrite,

    // flush 控制
    // IF_ID_Flush：清掉 ID 阶段当前指令
    // ID_EX_Flush：向 EX 阶段插入 bubble
    input              IF_ID_Flush,
    input              ID_EX_Flush,

    // 输入指令，来自 IM
    input      [31:0]  in_ins,

    // 各级指令
    output reg [31:0]  out_ins,     // ID  stage instruction
    output reg [31:0]  ex_ins,      // EX  stage instruction
    output reg [31:0]  mem_ins,     // MEM stage instruction
    output reg [31:0]  wb_ins,      // WB  stage instruction

    input      [31:0]  PC_in,

    output     [31:0]  PC_ex_out,
    //output     [31:0]  PC_mem_out,
    output     [31:0]  PC_wb_out
    
);
    reg [31:0] PC_reg;
    reg [31:0] PC_id, PC_ex, PC_mem, PC_wb;
    
    // RISC-V 标准 nop: addi x0, x0, 0
    localparam [31:0] NOP = 32'h00000013;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            out_ins <= NOP;
            ex_ins  <= NOP;
            mem_ins <= NOP;
            wb_ins  <= NOP;
        end
        else begin
            // =========================
            // IF/ID stage
            // =========================
            if (IF_ID_Flush) begin
                out_ins <= NOP;
            end
            else if (IRWrite) begin
                out_ins <= in_ins;
            end
            else begin
                out_ins <= out_ins;   // stall：保持 ID 阶段指令
            end

            // =========================
            // ID/EX stage
            // =========================
            if (ID_EX_Flush) begin
                ex_ins <= NOP;        // 插入 bubble
            end
            else begin
                ex_ins <= out_ins;
            end

            // =========================
            // EX/MEM stage
            // =========================
            mem_ins <= ex_ins;

            // =========================
            // MEM/WB stage
            // =========================
            wb_ins <= mem_ins;
        end
    end


// PC pipeline
    always @(posedge clk ) begin
        PC_reg <= PC_in ;
    end
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            PC_id   <= 32'h0000_2000;
            PC_ex   <= 32'h0000_2000;
            PC_mem  <= 32'h0000_2000;
            PC_wb   <= 32'h0000_2000;
        end
        else begin
            // =========================
            // IF/ID stage
            // =========================
            if(IF_ID_Flush) begin
                PC_id <= 32'h0000_2000 ;

            end
            else if (IRWrite) begin
                PC_id <= PC_reg;
            end
            else begin
                PC_id <= PC_id;   // stall：保持 ID 阶段 PC 不变
            end

            // =========================
            // ID/EX stage
            // =========================
            if(ID_EX_Flush)begin
                PC_ex <= 32'h0000_2000 ; 
            end
            else begin
                PC_ex <= PC_id;
            end
            

            // =========================
            // EX/MEM stage
            // =========================
            PC_mem <= PC_ex;

            // =========================
            // MEM/WB stage
            // =========================
            PC_wb <= PC_mem;
        end
    end

    assign PC_wb_out = PC_wb;
    assign PC_ex_out = PC_ex;
endmodule