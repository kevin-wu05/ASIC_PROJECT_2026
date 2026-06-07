`timescale 1ns/1ps

module tb_debounce_onepulse;
    reg clk;
    reg rst_n;
    reg din;
    wire level;
    wire pulse;

    integer errors;
    integer checks;
    integer pulse_count;

    debounce_onepulse #(
        .CNT_MAX(4),
        .CNT_W(3)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .din(din),
        .level(level),
        .pulse(pulse)
    );

    `include "tb_common.vh"

    initial clk = 1'b0;
    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (pulse)
            pulse_count = pulse_count + 1;
    end

    task cycle;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    task cycles;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1)
                cycle;
        end
    endtask

    task apply_reset;
        begin
            rst_n = 1'b0;
            din = 1'b0;
            pulse_count = 0;
            cycles(4);
            rst_n = 1'b1;
            cycles(2);
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq1(level, 1'b0, "reset level low");
        tb_check_eq1(pulse, 1'b0, "reset pulse low");
        tb_check_eq32(pulse_count, 0, "reset pulse count zero");

        din = 1'b1;
        cycles(2);
        tb_check_eq1(level, 1'b0, "short high glitch below threshold ignored");
        tb_check_eq32(pulse_count, 0, "short high glitch creates no pulse");
        din = 1'b0;
        cycles(5);
        tb_check_eq1(level, 1'b0, "level remains low after ignored glitch");

        din = 1'b1;
        cycles(5);
        tb_check_eq1(level, 1'b0, "stable high one cycle short of threshold not accepted");
        tb_check_eq32(pulse_count, 0, "no pulse before threshold");
        cycle;
        tb_check_eq1(level, 1'b1, "stable high reaches threshold and level rises");
        tb_check_eq1(pulse, 1'b1, "pulse high on first stable rising edge");
        cycle;
        tb_check_eq32(pulse_count, 1, "exactly one pulse on first stable rising edge");
        cycles(8);
        tb_check_eq1(level, 1'b1, "long hold remains high");
        tb_check_eq32(pulse_count, 1, "long hold does not retrigger pulse");

        din = 1'b0;
        cycles(5);
        tb_check_eq1(level, 1'b1, "release one cycle short of threshold still high");
        cycle;
        tb_check_eq1(level, 1'b0, "release threshold lowers level");
        tb_check_eq32(pulse_count, 1, "release creates no rising pulse");

        din = 1'b1;
        cycles(6);
        tb_check_eq1(level, 1'b1, "second stable press raises level again");
        tb_check_eq1(pulse, 1'b1, "pulse high on second stable rising edge");
        cycle;
        tb_check_eq32(pulse_count, 2, "second press creates second pulse");

        din = 1'b0;
        cycles(6);
        tb_check_eq1(level, 1'b0, "second release lowers level");
        tb_check_eq32(pulse_count, 2, "second release creates no pulse");

        din = 1'b1;
        cycles(6);
        tb_check_eq1(pulse, 1'b1, "pulse high on third stable rising edge");
        cycle;
        tb_check_eq32(pulse_count, 3, "third press creates third pulse");
        din = 1'b0;
        cycle;
        din = 1'b1;
        cycle;
        din = 1'b0;
        cycle;
        din = 1'b1;
        cycles(8);
        tb_check_eq1(level, 1'b1, "bounce while already high does not force low");
        tb_check_eq32(pulse_count, 3, "bounce while high creates no extra pulse");

        rst_n = 1'b0;
        cycles(2);
        rst_n = 1'b1;
        cycles(2);
        tb_check_eq1(level, 1'b0, "reset clears level even if din was high");
        tb_check_eq1(pulse, 1'b0, "reset clears pulse");

        tb_finish("tb_debounce_onepulse");
    end
endmodule
