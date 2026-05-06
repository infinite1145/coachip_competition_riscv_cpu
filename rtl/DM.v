`include "ctrl_signal_def.v"
module DM( Addr,WD,clk,DMCtrl,RD,Write_Back_WD,ForwardStore);
    input [11:2] Addr;
    input [31:0] WD;
    input clk;
    input DMCtrl;
    output reg [31:0] RD;
    input   [31:0]  Write_Back_WD ;
    input           ForwardStore ;
    
    
    reg     [31:0]  reg_WD ; 
    always @(posedge clk ) begin
        reg_WD <= WD ;
    end
    reg [31:0] memory[0:1023];
    always @(posedge clk) begin
        if (DMCtrl) begin
            if(ForwardStore)begin
                memory[Addr] <= Write_Back_WD;
            end
            else begin
                memory[Addr] <= reg_WD;
            end
        end
        else begin
            RD <= memory[Addr];
        end
    end // end always
endmodule