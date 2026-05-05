`include "ctrl_signal_def.v"

module MUX_3to1_B(
    X,
    Y,
    Z,
    control,
    ForwardB,
    MEM_forward_data,
    WB_forward_data,
    out
);
    input  [31:0] X;
    input  [31:0] Y;
    input  [11:0] Z;
    input  [1:0]  control;

    // added for forwarding
    input  [1:0]  ForwardB;
    input  [31:0] MEM_forward_data;
    input  [31:0] WB_forward_data;

    output reg signed [31:0] out;

    wire [31:0] X_forwarded;
    wire [31:0] Z_ext;

    // ForwardB only modifies the register operand X
    assign X_forwarded =
        (ForwardB == 2'b10) ? MEM_forward_data :
        (ForwardB == 2'b01) ? WB_forward_data  :
                              X;

    // explicit sign extension for 12-bit offset
    assign Z_ext = {{20{Z[11]}}, Z};

    always @(*) begin
        case (control)
            `ALUSrcB_B: begin
                out = X_forwarded;
            end

            `ALUSrcB_Imm: begin
                out = Y;
            end

            `ALUSrcB_Offset: begin
                out = Z_ext;
            end

            `ALUSrcB_else: begin
                out = X_forwarded;
            end

            default: begin
                out = X_forwarded;
            end
        endcase
    end

endmodule