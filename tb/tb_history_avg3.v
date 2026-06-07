`timescale 1ns/1ps

module tb_history_avg3;
    reg clk;
    reg rst_n;
    reg push_valid;
    reg [12:0] push_value_ms;
    wire [12:0] avg_ms;
    wire [1:0] valid_count;

    integer errors;
    integer checks;

    history_avg3 dut (
        .clk(clk),
        .rst_n(rst_n),
        .push_valid(push_valid),
        .push_value_ms(push_value_ms),
        .avg_ms(avg_ms),
        .valid_count(valid_count)
    );

    `include "tb_common.vh"

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task cycle;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    task apply_reset;
        begin
            rst_n = 1'b0;
            push_valid = 1'b0;
            push_value_ms = 13'd0;
            repeat (3) cycle;
            rst_n = 1'b1;
            cycle;
        end
    endtask

    task push_sample;
        input [12:0] value;
        begin
            push_value_ms = value;
            push_valid = 1'b1;
            cycle;
            push_valid = 1'b0;
            cycle;
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq32(valid_count, 0, "reset valid_count zero");
        tb_check_eq32(avg_ms, 0, "reset avg zero");

        push_value_ms = 13'd1234;
        push_valid = 1'b0;
        cycle;
        tb_check_eq32(valid_count, 0, "push_valid low does not store sample");
        tb_check_eq32(avg_ms, 0, "avg remains zero without valid sample");

        push_sample(13'd100);
        tb_check_eq32(valid_count, 1, "first sample count one");
        tb_check_eq32(avg_ms, 100, "average of one sample");

        push_sample(13'd200);
        tb_check_eq32(valid_count, 2, "second sample count two");
        tb_check_eq32(avg_ms, 150, "average of two samples");

        push_sample(13'd400);
        tb_check_eq32(valid_count, 3, "third sample count saturated at three");
        tb_check_eq32(avg_ms, 233, "average of 100 200 400 truncates");

        push_sample(13'd700);
        tb_check_eq32(valid_count, 3, "fourth sample keeps count at three");
        tb_check_eq32(avg_ms, 433, "sliding average uses latest three 700 400 200");

        push_sample(13'd5000);
        tb_check_eq32(valid_count, 3, "fifth sample keeps count at three");
        tb_check_eq32(avg_ms, 2033, "sliding average uses latest three 5000 700 400");

        push_sample(13'd0);
        tb_check_eq32(valid_count, 3, "zero value is accepted if marked valid");
        tb_check_eq32(avg_ms, 1900, "zero sample participates in latest-three average");

        rst_n = 1'b0;
        cycle;
        rst_n = 1'b1;
        cycle;
        tb_check_eq32(valid_count, 0, "reset clears history after samples");
        tb_check_eq32(avg_ms, 0, "reset clears average after samples");

        tb_finish("tb_history_avg3");
    end
endmodule
