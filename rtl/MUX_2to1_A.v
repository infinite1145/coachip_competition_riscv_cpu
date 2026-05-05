`include "ctrl_signal_def.v"

module MUX_2to1_A(
    X,
    Y,
    control,
    ForwardA,
    MEM_forward_data,
    WB_forward_data,
    out
);
    input  [31:0] X;
    input  [4:0]  Y;
    input         control;

    // added for forwarding
    input  [1:0]  ForwardA;
    input  [31:0] MEM_forward_data;
    input  [31:0] WB_forward_data;

    output [31:0] out;

    wire [31:0] X_forwarded;

    // ForwardA only modifies the register operand X
    assign X_forwarded =
        (ForwardA == 2'b10) ? MEM_forward_data :
        (ForwardA == 2'b01) ? WB_forward_data  :
                              X;

    // original ALUSrcA selection
    assign out = (control == 1'b0) ? X_forwarded : {27'b0, Y[4:0]};

endmodule