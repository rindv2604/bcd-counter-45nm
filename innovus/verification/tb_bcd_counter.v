`timescale 1ns/1ps

module tb_bcd_counter;
    reg clk = 1'b0;
    reg rst = 1'b1;
    wire q3, q2, q1, q0;

    bcd_counter dut (
        .clk(clk),
        .rst(rst),
        .q3(q3),
        .q2(q2),
        .q1(q1),
        .q0(q0)
    );

    always #5 clk = ~clk;

    task check_q;
        input [3:0] expected;
        begin
            if ({q3, q2, q1, q0} !== expected)
                $fatal(1, "Time %0t: expected q=%0d, got q=%0d", $time, expected, {q3, q2, q1, q0});
        end
    endtask

    task tick_and_check;
        input [3:0] expected;
        begin
            @(posedge clk);
            #1;
            check_q(expected);
            $display("%9d |  %b  | %b  %b  %b  %b  | %7d",
                     $time, rst, q3, q2, q1, q0, {q3, q2, q1, q0});
        end
    endtask

    initial begin : stimulus
        integer step;

        $dumpfile("bcd_counter.vcd");
        $dumpvars(1, tb_bcd_counter);
        $display(" Time (ns) | rst | q3 q2 q1 q0 | Decimal");

        tick_and_check(0);
        @(negedge clk);
        rst = 1'b0;
        for (step = 1; step <= 23; step = step + 1)
            tick_and_check(step % 10);

        @(negedge clk);
        rst = 1'b1;
        #1;
        check_q(3);
        tick_and_check(0);
        tick_and_check(0);
        @(negedge clk);
        rst = 1'b0;
        tick_and_check(1);

        $display("PASS: count, wraparound, and synchronous reset");
        $finish;
    end
endmodule
