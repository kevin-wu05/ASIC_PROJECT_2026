`timescale 1ns/1ps

module tb_reaction_fsm;
    localparam [2:0] S_IDLE        = 3'd0;
    localparam [2:0] S_WAIT_RANDOM = 3'd1;
    localparam [2:0] S_PROMPT      = 3'd2;
    localparam [2:0] S_SHOW_RESULT = 3'd3;
    localparam [2:0] S_SHOW_AVG    = 3'd4;

    localparam [2:0] DM_DASH  = 3'd0;
    localparam [2:0] DM_BAR   = 3'd1;
    localparam [2:0] DM_FAIL  = 3'd2;
    localparam [2:0] DM_VALUE = 3'd3;
    localparam [2:0] DM_AVG   = 3'd4;
    localparam [2:0] DM_IDLE  = 3'd5;

    reg clk;
    reg rst_n;
    reg start_pulse;
    reg start_level;
    reg react_pulse;
    reg ms_tick;
    reg [12:0] random_wait_ms;
    reg [12:0] timer_value_ms;
    reg timer_timeout_pulse;
    reg [12:0] avg_ms;
    reg [1:0] avg_count;

    wire timer_enable;
    wire timer_clr_pulse;
    wire hist_push_pulse;
    wire [12:0] hist_value_ms;
    wire [2:0] disp_mode;
    wire [12:0] disp_value_ms;
    wire [2:0] state;
    wire last_fail;
    wire [12:0] last_result_ms;
    wire [12:0] wait_target_ms;
    wire [12:0] wait_counter_ms;

    integer errors;
    integer checks;
    integer i;

    reaction_fsm dut (
        .clk(clk),
        .rst_n(rst_n),
        .start_pulse(start_pulse),
        .start_level(start_level),
        .react_pulse(react_pulse),
        .ms_tick(ms_tick),
        .random_wait_ms(random_wait_ms),
        .timer_value_ms(timer_value_ms),
        .timer_timeout_pulse(timer_timeout_pulse),
        .avg_ms(avg_ms),
        .avg_count(avg_count),
        .timer_enable(timer_enable),
        .timer_clr_pulse(timer_clr_pulse),
        .hist_push_pulse(hist_push_pulse),
        .hist_value_ms(hist_value_ms),
        .disp_mode(disp_mode),
        .disp_value_ms(disp_value_ms),
        .state(state),
        .last_fail(last_fail),
        .last_result_ms(last_result_ms),
        .wait_target_ms(wait_target_ms),
        .wait_counter_ms(wait_counter_ms)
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
            start_pulse = 1'b0;
            start_level = 1'b0;
            react_pulse = 1'b0;
            ms_tick = 1'b0;
            random_wait_ms = 13'd500;
            timer_value_ms = 13'd0;
            timer_timeout_pulse = 1'b0;
            avg_ms = 13'd0;
            avg_count = 2'd0;
            repeat (3) cycle;
            rst_n = 1'b1;
            cycle;
        end
    endtask

    task pulse_start_press;
        begin
            start_level = 1'b1;
            start_pulse = 1'b1;
            cycle;
            start_pulse = 1'b0;
            cycle;
        end
    endtask

    task release_start;
        begin
            start_level = 1'b0;
            cycle;
        end
    endtask

    task tap_start;
        begin
            pulse_start_press;
            release_start;
        end
    endtask

    task pulse_react;
        begin
            react_pulse = 1'b1;
            cycle;
            react_pulse = 1'b0;
            cycle;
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

    task enter_wait;
        input [12:0] wait_value;
        begin
            random_wait_ms = wait_value;
            tap_start;
            tb_check_eq32(state, S_WAIT_RANDOM, "START release enters WAIT_RANDOM");
            tb_check_eq32(wait_target_ms, wait_value, "wait target latched on START press");
        end
    endtask

    task advance_wait_ticks;
        input integer ticks;
        begin
            for (i = 0; i < ticks; i = i + 1)
                pulse_ms;
        end
    endtask

    task enter_prompt;
        input [12:0] wait_value;
        begin
            enter_wait(wait_value);
            if (wait_value > 1)
                advance_wait_ticks(wait_value - 1);
            tb_check_eq32(state, S_WAIT_RANDOM, "still waiting before final wait tick");
            ms_tick = 1'b1;
            cycle;
            ms_tick = 1'b0;
            tb_check_eq32(state, S_PROMPT, "wait target expiry enters PROMPT");
            tb_check_eq1(timer_clr_pulse, 1'b1, "timer clear pulses at PROMPT entry");
            cycle;
            tb_check_eq1(timer_clr_pulse, 1'b0, "timer clear is one clock");
        end
    endtask

    task check_show_fail;
        input [1023:0] msg;
        begin
            tb_check_eq32(state, S_SHOW_RESULT, {msg, " state result"});
            tb_check_eq1(last_fail, 1'b1, {msg, " last_fail"});
            tb_check_eq32(disp_mode, DM_FAIL, {msg, " display fail"});
            tb_check_eq1(hist_push_pulse, 1'b0, {msg, " no history push"});
        end
    endtask

    task react_with_value;
        input [12:0] value;
        begin
            timer_value_ms = value;
            pulse_react;
        end
    endtask

    task result_to_avg;
        begin
            pulse_start_press;
            tb_check_eq32(state, S_SHOW_RESULT, "holding START in result does not advance");
            release_start;
            tb_check_eq32(state, S_SHOW_AVG, "START release in result enters AVG");
        end
    endtask

    task avg_to_wait;
        input [12:0] wait_value;
        begin
            random_wait_ms = wait_value;
            pulse_start_press;
            tb_check_eq32(state, S_SHOW_AVG, "holding START in avg does not advance");
            tb_check_eq32(wait_target_ms, wait_value, "avg START latches next wait target");
            release_start;
            tb_check_eq32(state, S_WAIT_RANDOM, "START release in avg enters next WAIT_RANDOM");
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq32(state, S_IDLE, "reset enters IDLE");
        tb_check_eq32(disp_mode, DM_IDLE, "IDLE has dedicated display mode");
        tb_check_eq32(disp_value_ms, 0, "IDLE display value zero");
        tb_check_eq1(timer_enable, 1'b0, "timer disabled in IDLE");
        tb_check_eq1(hist_push_pulse, 1'b0, "history push low after reset");

        random_wait_ms = 13'd777;
        pulse_start_press;
        tb_check_eq32(state, S_IDLE, "START press alone does not leave IDLE");
        tb_check_eq32(wait_target_ms, 777, "START press latches wait in IDLE");
        tb_check_eq1(timer_enable, 1'b0, "timer still disabled while START held in IDLE");
        release_start;
        tb_check_eq32(state, S_WAIT_RANDOM, "START release leaves IDLE");
        tb_check_eq32(disp_mode, DM_DASH, "WAIT_RANDOM display is DASH");

        apply_reset;
        enter_wait(13'd500);
        tb_check_eq32(wait_counter_ms, 0, "wait counter starts at zero");
        react_pulse = 1'b1;
        ms_tick = 1'b1;
        cycle;
        react_pulse = 1'b0;
        ms_tick = 1'b0;
        check_show_fail("early react at wait start");
        tb_check_eq32(last_result_ms, 0, "early fail result value zero");

        apply_reset;
        enter_wait(13'd5);
        advance_wait_ticks(4);
        tb_check_eq32(state, S_WAIT_RANDOM, "still waiting one tick before target");
        tb_check_eq32(wait_counter_ms, 4, "wait counter reaches target minus one");
        react_pulse = 1'b1;
        ms_tick = 1'b1;
        cycle;
        react_pulse = 1'b0;
        ms_tick = 1'b0;
        tb_check_eq32(state, S_PROMPT, "react on exact expiry tick is not early fail");

        apply_reset;
        enter_prompt(13'd3);
        tb_check_eq32(disp_mode, DM_BAR, "PROMPT display is BAR");
        tb_check_eq1(timer_enable, 1'b1, "timer enabled only in PROMPT");
        start_pulse = 1'b1;
        start_level = 1'b1;
        cycle;
        start_pulse = 1'b0;
        release_start;
        tb_check_eq32(state, S_PROMPT, "START ignored in PROMPT");

        react_with_value(13'd0);
        check_show_fail("0ms reaction fail");
        tb_check_eq32(last_result_ms, 0, "0ms fail records 0");

        apply_reset;
        enter_prompt(13'd3);
        react_with_value(13'd99);
        check_show_fail("99ms reaction fail");
        tb_check_eq32(last_result_ms, 99, "99ms fail records 99");

        apply_reset;
        enter_prompt(13'd3);
        react_with_value(13'd100);
        tb_check_eq32(state, S_SHOW_RESULT, "100ms reaction reaches result");
        tb_check_eq1(last_fail, 1'b0, "100ms is valid");
        tb_check_eq32(last_result_ms, 100, "100ms result recorded");
        tb_check_eq32(disp_mode, DM_VALUE, "valid result display is VALUE");
        tb_check_eq32(disp_value_ms, 100, "valid result display value");
        tb_check_eq1(hist_push_pulse, 1'b0, "history push is one clock and already low after pulse task");

        apply_reset;
        enter_prompt(13'd3);
        timer_value_ms = 13'd250;
        react_pulse = 1'b1;
        cycle;
        tb_check_eq1(hist_push_pulse, 1'b1, "valid reaction produces history push during reaction clock");
        tb_check_eq32(hist_value_ms, 250, "history push carries reaction time");
        react_pulse = 1'b0;
        cycle;
        tb_check_eq1(hist_push_pulse, 1'b0, "history push is one clock");

        apply_reset;
        enter_prompt(13'd3);
        react_with_value(13'd5000);
        tb_check_eq1(last_fail, 1'b0, "5000ms is valid boundary");
        tb_check_eq32(last_result_ms, 5000, "5000ms result recorded");
        tb_check_eq32(disp_value_ms, 5000, "5000ms displayed as value");

        apply_reset;
        enter_prompt(13'd3);
        react_with_value(13'd5001);
        check_show_fail("5001ms reaction fail");
        tb_check_eq32(last_result_ms, 5001, "5001ms fail records value");

        apply_reset;
        enter_prompt(13'd3);
        timer_value_ms = 13'd5001;
        timer_timeout_pulse = 1'b1;
        cycle;
        timer_timeout_pulse = 1'b0;
        check_show_fail("timeout pulse fail");
        tb_check_eq32(last_result_ms, 5001, "timeout records 5001");

        avg_ms = 13'd321;
        avg_count = 2'd3;
        result_to_avg;
        tb_check_eq32(disp_mode, DM_AVG, "AVG display mode");
        tb_check_eq32(disp_value_ms, 321, "AVG displays avg_ms when samples exist");
        avg_to_wait(13'd888);

        apply_reset;
        enter_prompt(13'd3);
        react_with_value(13'd123);
        avg_count = 2'd0;
        avg_ms = 13'd999;
        result_to_avg;
        tb_check_eq32(disp_value_ms, 0, "AVG displays 0000 when no valid samples");

        rst_n = 1'b0;
        cycle;
        tb_check_eq32(state, S_IDLE, "reset from AVG returns to IDLE");
        rst_n = 1'b1;
        cycle;

        tb_finish("tb_reaction_fsm");
    end
endmodule
