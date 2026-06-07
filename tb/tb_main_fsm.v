`timescale 1ns/1ps

module tb_main_fsm;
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
    integer wait_target;
    integer s1;
    integer s2;
    integer s3;
    integer s4;
    integer expected_avg;
    reg [6:0] seg_seen0;
    reg [6:0] seg_seen1;
    reg [6:0] seg_seen2;
    reg [6:0] seg_seen3;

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

    task press_start_clean;
        begin
            btn_start = 1'b1;
            cycles(8);
        end
    endtask

    task release_start_clean;
        begin
            btn_start = 1'b0;
            cycles(8);
        end
    endtask

    task tap_start_clean;
        begin
            press_start_clean;
            release_start_clean;
        end
    endtask

    task tap_react_clean;
        begin
            btn_react = 1'b1;
            cycles(8);
            btn_react = 1'b0;
            cycles(8);
        end
    endtask

    task react_press_only;
        begin
            btn_react = 1'b1;
            cycles(8);
        end
    endtask

    task react_release_only;
        begin
            btn_react = 1'b0;
            cycles(8);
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

    task start_round_and_prompt;
        begin
            tap_start_clean;
            wait_for_state(S_WAIT_RANDOM, 200, "round enters WAIT_RANDOM");
            tb_check_eq32(vga_disp_mode, DM_DASH, "WAIT_RANDOM exports DM_DASH");
            wait_target = dut.u_fsm.wait_target_ms;
            tb_check_range32(wait_target, 500, 5000, "latched wait target in PDF range");
            wait_for_state(S_PROMPT, 70000, "round reaches PROMPT after wait");
            tb_check_eq32(vga_disp_mode, DM_BAR, "PROMPT exports DM_BAR");
            tb_check_eq1(dut.u_fsm.timer_enable, 1'b1, "timer enabled in PROMPT");
        end
    endtask

    task next_round_from_result;
        begin
            tap_start_clean;
            wait_for_state(S_SHOW_AVG, 200, "START from result enters AVG");
            tb_check_eq32(vga_disp_mode, DM_AVG, "AVG exports DM_AVG");
            tap_start_clean;
            wait_for_state(S_WAIT_RANDOM, 200, "START from AVG enters next WAIT_RANDOM");
        end
    endtask

    task run_valid_round;
        input integer react_ms;
        output integer measured;
        begin
            start_round_and_prompt;
            wait_ms_ticks(react_ms);
            tap_react_clean;
            wait_for_state(S_SHOW_RESULT, 200, "valid round reaches result");
            tb_check_eq1(dut.u_fsm.last_fail, 1'b0, "valid round not fail");
            tb_check_range32(dut.u_fsm.last_result_ms, react_ms - 2, react_ms + 2, "measured value near requested ms");
            tb_check_eq32(vga_disp_mode, DM_VALUE, "result exports DM_VALUE");
            tb_check_eq32(vga_disp_value_ms, dut.u_fsm.last_result_ms, "result export value matches FSM");
            measured = dut.u_fsm.last_result_ms;
        end
    endtask

    task sample_seg_scan;
        integer k;
        begin
            seg_seen0 = 7'h7f;
            seg_seen1 = 7'h7f;
            seg_seen2 = 7'h7f;
            seg_seen3 = 7'h7f;
            for (k = 0; k < 40; k = k + 1) begin
                cycle;
                case (an)
                    4'b1110: seg_seen0 = seg;
                    4'b1101: seg_seen1 = seg;
                    4'b1011: seg_seen2 = seg;
                    4'b0111: seg_seen3 = seg;
                    default: ;
                endcase
            end
        end
    endtask

    task check_seg_all;
        input [6:0] expected;
        input [1023:0] msg;
        begin
            sample_seg_scan;
            tb_check_eq32({25'd0, seg_seen0}, {25'd0, expected}, {msg, " d0"});
            tb_check_eq32({25'd0, seg_seen1}, {25'd0, expected}, {msg, " d1"});
            tb_check_eq32({25'd0, seg_seen2}, {25'd0, expected}, {msg, " d2"});
            tb_check_eq32({25'd0, seg_seen3}, {25'd0, expected}, {msg, " d3"});
        end
    endtask

    task check_seg_fail_word;
        begin
            sample_seg_scan;
            tb_check_eq32({25'd0, seg_seen0}, {25'd0, 7'b1000111}, "FAIL word d0 is L");
            tb_check_eq32({25'd0, seg_seen1}, {25'd0, 7'b1111011}, "FAIL word d1 is i");
            tb_check_eq32({25'd0, seg_seen2}, {25'd0, 7'b0001000}, "FAIL word d2 is a");
            tb_check_eq32({25'd0, seg_seen3}, {25'd0, 7'b0001110}, "FAIL word d3 is F");
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq32(dut.u_fsm.state, S_IDLE, "reset enters IDLE");
        tb_check_eq32(vga_disp_mode, DM_IDLE, "reset exports DM_IDLE");
        tb_check_eq32(vga_disp_value_ms, 0, "reset display value zero");
        tb_check_eq32(vga_avg_count, 0, "reset average count zero");
        tb_check_eq32(vga_avg_ms, 0, "reset average zero");
        tb_check_eq1(dp, 1'b1, "decimal point disabled");
        check_seg_all(7'b0111111, "IDLE seven-segment shows dash");

        start_round_and_prompt;
        check_seg_all(7'b1111001, "PROMPT seven-segment shows bar approximation");
        react_press_only;
        wait_for_state(S_SHOW_RESULT, 200, "0ms reaction reaches result");
        react_release_only;
        tb_check_eq1(dut.u_fsm.last_fail, 1'b1, "0ms reaction fails");
        tb_check_eq32(vga_disp_mode, DM_FAIL, "0ms fail exports DM_FAIL");
        check_seg_fail_word;

        tap_start_clean;
        wait_for_state(S_SHOW_AVG, 200, "fail result can enter AVG");
        tb_check_eq32(vga_disp_value_ms, 0, "AVG with no valid history displays zero");
        tb_check_eq32(vga_avg_count, 0, "fail did not update history");
        tap_start_clean;
        wait_for_state(S_WAIT_RANDOM, 200, "restart after fail average");
        tap_react_clean;
        wait_for_state(S_SHOW_RESULT, 200, "early reaction reaches result");
        tb_check_eq1(dut.u_fsm.last_fail, 1'b1, "early reaction fails");
        tb_check_eq32(vga_avg_count, 0, "early fail did not update history");

        next_round_from_result;
        start_round_and_prompt;
        wait_ms_ticks(99);
        tap_react_clean;
        wait_for_state(S_SHOW_RESULT, 200, "99ms reaction reaches result");
        tb_check_eq1(dut.u_fsm.last_fail, 1'b1, "99ms reaction fails");
        tb_check_eq32(vga_avg_count, 0, "99ms fail did not update history");

        next_round_from_result;
        run_valid_round(100, s1);
        tb_check_eq32(vga_avg_count, 1, "100ms valid updates history count one");
        tb_check_eq32(vga_avg_ms, s1, "average equals first valid value");

        next_round_from_result;
        run_valid_round(250, s2);
        tb_check_eq32(vga_avg_count, 2, "second valid updates history count two");
        expected_avg = (s1 + s2) / 2;
        tb_check_eq32(vga_avg_ms, expected_avg, "average over first two valid values");

        next_round_from_result;
        run_valid_round(500, s3);
        tb_check_eq32(vga_avg_count, 3, "third valid updates history count three");
        expected_avg = (s1 + s2 + s3) / 3;
        tb_check_eq32(vga_avg_ms, expected_avg, "average over three valid values");

        next_round_from_result;
        run_valid_round(1000, s4);
        tb_check_eq32(vga_avg_count, 3, "fourth valid keeps history count three");
        expected_avg = (s2 + s3 + s4) / 3;
        tb_check_eq32(vga_avg_ms, expected_avg, "average slides to latest three values");

        next_round_from_result;
        start_round_and_prompt;
        wait_ms_ticks(5002);
        wait_for_state(S_SHOW_RESULT, 1000, "timeout reaches result");
        tb_check_eq1(dut.u_fsm.last_fail, 1'b1, ">5000ms timeout fails");
        tb_check_eq32(dut.u_fsm.last_result_ms, 5001, "timeout records 5001");
        tb_check_eq32(vga_avg_count, 3, "timeout fail does not update history count");

        tb_finish("tb_main_fsm");
    end
endmodule
