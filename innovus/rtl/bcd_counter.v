`timescale 1ns/1ps

module bcd_counter (
    input  wire clk,
    input  wire rst,
    output wire q3,
    output wire q2,
    output wire q1,
    output wire q0
);
    reg [3:0] count;

    assign {q3, q2, q1, q0} = count;

    always @(posedge clk) begin
        if (rst || (count[3] & count[0]))
            count <= 4'd0;
        else
            count <= count + 4'd1;
    end
endmodule
