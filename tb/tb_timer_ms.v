`timescale 1ns/1ps

module tb_timer_ms;
    reg clk;
    reg rst_n;
    reg clr;
    reg en;
    reg ms_tick;
    wire [12:0] value_ms;
    wire timeout_pulse;

    integer errors;
    integer checks;
    integer i;

    timer_ms dut (
        .clk(clk),
        .rst_n(rst_n),
        .clr(clr),
        .en(en),
        .ms_tick(ms_tick),
        .value_ms(value_ms),
        .timeout_pulse(timeout_pulse)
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

    task pulse_ms;
        begin
            ms_tick = 1'b1;
            cycle;
            ms_tick = 1'b0;
            cycle;
        end
    endtask

    task apply_reset;
        begin
            rst_n = 1'b0;
            clr = 1'b0;
            en = 1'b0;
            ms_tick = 1'b0;
            repeat (3) cycle;
            rst_n = 1'b1;
            cycle;
        end
    endtask

    task count_to;
        input integer target;
        begin
            for (i = value_ms; i < target; i = i + 1) begin
                pulse_ms;
            end
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq32(value_ms, 0, "reset clears value_ms");
        tb_check_eq1(timeout_pulse, 1'b0, "reset clears timeout_pulse");

        en = 1'b0;
        pulse_ms;
        tb_check_eq32(value_ms, 0, "disabled timer ignores ms_tick");

        en = 1'b1;
        pulse_ms;
        tb_check_eq32(value_ms, 1, "enabled timer increments once");
        tb_check_eq1(timeout_pulse, 1'b0, "no timeout at value 1");

        ms_tick = 1'b1;
        cycle;
        tb_check_eq32(value_ms, 2, "continuous high ms_tick increments once per clock");
        cycle;
        tb_check_eq32(value_ms, 3, "continuous high ms_tick increments every clock by design");
        ms_tick = 1'b0;
        cycle;
        tb_check_eq32(value_ms, 3, "timer holds when ms_tick returns low");

        clr = 1'b1;
        ms_tick = 1'b1;
        cycle;
        tb_check_eq32(value_ms, 0, "clear has priority over enabled tick");
        tb_check_eq1(timeout_pulse, 1'b0, "clear suppresses timeout pulse");
        clr = 1'b0;
        ms_tick = 1'b0;
        cycle;

        en = 1'b0;
        clr = 1'b1;
        cycle;
        clr = 1'b0;
        cycle;
        tb_check_eq32(value_ms, 0, "clear works while disabled");

        en = 1'b1;
        count_to(4998);
        tb_check_eq32(value_ms, 4998, "timer reaches 4998");
        tb_check_eq1(timeout_pulse, 1'b0, "no timeout before 5000");

        pulse_ms;
        tb_check_eq32(value_ms, 4999, "timer reaches 4999");
        tb_check_eq1(timeout_pulse, 1'b0, "no timeout at 4999");

        pulse_ms;
        tb_check_eq32(value_ms, 5000, "timer reaches valid boundary 5000");
        tb_check_eq1(timeout_pulse, 1'b0, "no timeout when value becomes 5000");

        ms_tick = 1'b1;
        cycle;
        tb_check_eq32(value_ms, 5001, "timer advances to 5001 on next tick");
        tb_check_eq1(timeout_pulse, 1'b1, "timeout pulses crossing beyond 5000");
        ms_tick = 1'b0;
        cycle;
        tb_check_eq1(timeout_pulse, 1'b0, "timeout pulse is one clock");

        pulse_ms;
        tb_check_eq32(value_ms, 5001, "timer saturates at 5001");
        tb_check_eq1(timeout_pulse, 1'b0, "timeout does not repeat after saturation");

        clr = 1'b1;
        cycle;
        clr = 1'b0;
        cycle;
        tb_check_eq32(value_ms, 0, "clear after timeout returns to zero");
        tb_check_eq1(timeout_pulse, 1'b0, "timeout remains low after clear");

        tb_finish("tb_timer_ms");
    end
endmodule
