`timescale 1ns/1ps

module tb_start_armed;
    localparam [2:0] S_IDLE        = 3'd0;
    localparam [2:0] S_WAIT_RANDOM = 3'd1;
    localparam [2:0] S_PROMPT      = 3'd2;
    localparam [2:0] S_SHOW_RESULT = 3'd3;
    localparam [2:0] S_SHOW_AVG    = 3'd4;

    reg clk;
    reg rst_n;
    reg btn_start;
    reg btn_react;
    wire [6:0] seg;
    wire dp;
    wire [3:0] an;
    wire [2:0] vga_disp_mode;
    wire [12:0] vga_disp_value_ms;
    wire [12:0] vga_avg_ms;
    wire [1:0] vga_avg_count;

    integer errors;
    integer checks;
    integer timeout;

    main_fsm #(
        .MS_DIV(10),
        .SCAN_DIV(2),
        .DEBOUNCE_CYCLES(3),
        .RNG_SEED(16'h1ACE)
    ) dut (
        .clk_100m(clk),
        .rst_n(rst_n),
        .btn_start(btn_start),
        .btn_react(btn_react),
        .seg(seg),
        .dp(dp),
        .an(an),
        .vga_disp_mode(vga_disp_mode),
        .vga_disp_value_ms(vga_disp_value_ms),
        .vga_avg_ms(vga_avg_ms),
        .vga_avg_count(vga_avg_count)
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
            btn_start = 1'b0;
            btn_react = 1'b0;
            cycles(5);
            rst_n = 1'b1;
            cycles(5);
        end
    endtask

    task wait_for_state;
        input [2:0] target;
        input integer max_cycles;
        input [1023:0] msg;
        begin
            timeout = 0;
            while ((dut.u_fsm.state !== target) && (timeout < max_cycles)) begin
                cycle;
                timeout = timeout + 1;
            end
            tb_check_eq32(dut.u_fsm.state, target, msg);
        end
    endtask

    task stable_press_start;
        begin
            btn_start = 1'b1;
            cycles(8);
        end
    endtask

    task stable_release_start;
        begin
            btn_start = 1'b0;
            cycles(8);
        end
    endtask

    task stable_tap_start;
        begin
            stable_press_start;
            stable_release_start;
        end
    endtask

    task ultra_short_start;
        begin
            btn_start = 1'b1;
            cycle;
            btn_start = 1'b0;
            cycles(8);
        end
    endtask

    task bouncy_start;
        begin
            btn_start = 1'b1; cycle;
            btn_start = 1'b0; cycle;
            btn_start = 1'b1; cycle;
            btn_start = 1'b0; cycle;
            btn_start = 1'b1; cycles(8);
            btn_start = 1'b0; cycles(8);
        end
    endtask

    task wait_ms_ticks;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1) begin
                @(posedge dut.ms_tick);
                #1;
            end
        end
    endtask

    task enter_prompt;
        begin
            stable_tap_start;
            wait_for_state(S_WAIT_RANDOM, 200, "enter_prompt reaches WAIT_RANDOM");
            wait_for_state(S_PROMPT, 70000, "enter_prompt reaches PROMPT");
        end
    endtask

    task finish_valid_round;
        input integer react_ms;
        begin
            wait_ms_ticks(react_ms);
            btn_react = 1'b1;
            cycles(8);
            btn_react = 1'b0;
            cycles(8);
            wait_for_state(S_SHOW_RESULT, 200, "valid reaction reaches result");
            tb_check_eq1(dut.u_fsm.last_fail, 1'b0, "valid reaction not fail");
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq32(dut.u_fsm.state, S_IDLE, "reset state IDLE");
        ultra_short_start;
        tb_check_eq32(dut.u_fsm.state, S_IDLE, "ultra short START filtered in IDLE");

        stable_press_start;
        tb_check_eq32(dut.u_fsm.state, S_IDLE, "stable START press held in IDLE");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b1, "START press arms in IDLE");
        stable_release_start;
        wait_for_state(S_WAIT_RANDOM, 50, "START release advances to WAIT_RANDOM");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b0, "armed clears after IDLE advance");

        stable_press_start;
        cycles(10);
        tb_check_eq32(dut.u_fsm.state, S_WAIT_RANDOM, "START press ignored in WAIT_RANDOM");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b0, "WAIT_RANDOM clears armed");
        stable_release_start;
        tb_check_eq32(dut.u_fsm.state, S_WAIT_RANDOM, "START release ignored in WAIT_RANDOM");

        wait_for_state(S_PROMPT, 70000, "round reaches PROMPT");
        stable_press_start;
        tb_check_eq32(dut.u_fsm.state, S_PROMPT, "START press ignored in PROMPT");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b0, "PROMPT clears armed");
        stable_release_start;
        finish_valid_round(150);

        stable_press_start;
        tb_check_eq32(dut.u_fsm.state, S_SHOW_RESULT, "holding START stays in RESULT");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b1, "RESULT press arms");
        stable_release_start;
        wait_for_state(S_SHOW_AVG, 50, "RESULT release advances to AVG");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b0, "armed clears after RESULT advance");

        stable_press_start;
        tb_check_eq32(dut.u_fsm.state, S_SHOW_AVG, "holding START stays in AVG");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b1, "AVG press arms");
        stable_release_start;
        wait_for_state(S_WAIT_RANDOM, 50, "AVG release advances to WAIT_RANDOM");
        tb_check_eq1(dut.u_fsm.start_armed, 1'b0, "armed clears after AVG advance");

        apply_reset;
        bouncy_start;
        wait_for_state(S_WAIT_RANDOM, 100, "bouncy START still creates one valid advance");

        apply_reset;
        stable_press_start;
        tb_check_eq1(dut.u_fsm.start_armed, 1'b1, "armed before reset while held");
        rst_n = 1'b0;
        cycles(2);
        tb_check_eq1(dut.u_fsm.start_armed, 1'b0, "reset clears armed while START held");
        rst_n = 1'b1;
        cycles(8);
        tb_check_eq1(dut.u_fsm.start_armed, 1'b1, "held START is re-detected after reset release");
        stable_release_start;
        wait_for_state(S_WAIT_RANDOM, 100, "release after reset-held START advances once");

        tb_finish("tb_start_armed");
    end
endmodule
