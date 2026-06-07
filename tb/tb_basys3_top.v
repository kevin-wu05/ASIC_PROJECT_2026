`timescale 1ns/1ps

module tb_basys3_top;
    localparam [2:0] S_IDLE        = 3'd0;
    localparam [2:0] S_WAIT_RANDOM = 3'd1;
    localparam [2:0] S_PROMPT      = 3'd2;
    localparam [2:0] S_SHOW_RESULT = 3'd3;
    localparam [2:0] S_SHOW_AVG    = 3'd4;

    reg clk_100m;
    reg btnC;
    reg btnU;
    reg btnD;
    wire [6:0] seg;
    wire dp;
    wire [3:0] an;
    wire [3:0] vga_r;
    wire [3:0] vga_g;
    wire [3:0] vga_b;
    wire vga_hs;
    wire vga_vs;
    wire [15:0] led;

    integer errors;
    integer checks;
    integer timeout;
    integer saw_an0;
    integer saw_an1;
    integer saw_an2;
    integer saw_an3;
    integer saw_hs_low;
    integer saw_vs_low;
    integer i;

    basys3_top dut (
        .clk_100m(clk_100m),
        .btnC(btnC),
        .btnU(btnU),
        .btnD(btnD),
        .seg(seg),
        .dp(dp),
        .an(an),
        .vga_r(vga_r),
        .vga_g(vga_g),
        .vga_b(vga_b),
        .vga_hs(vga_hs),
        .vga_vs(vga_vs),
        .led(led)
    );

    defparam dut.u_main_fsm.MS_DIV = 10;
    defparam dut.u_main_fsm.SCAN_DIV = 2;
    defparam dut.u_main_fsm.DEBOUNCE_CYCLES = 3;
    defparam dut.u_main_fsm.RNG_SEED = 16'h1ACE;

    `include "tb_common.vh"

    initial clk_100m = 1'b0;
    always #5 clk_100m = ~clk_100m;

    task cycle;
        begin
            @(posedge clk_100m);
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

    task apply_board_reset;
        begin
            btnD = 1'b1;
            btnC = 1'b0;
            btnU = 1'b0;
            cycles(20);
            btnD = 1'b0;
            cycles(20);
        end
    endtask

    task wait_for_state;
        input [2:0] target;
        input integer max_cycles;
        input [1023:0] msg;
        begin
            timeout = 0;
            while ((dut.u_main_fsm.u_fsm.state !== target) && (timeout < max_cycles)) begin
                cycle;
                timeout = timeout + 1;
            end
            tb_check_eq32(dut.u_main_fsm.u_fsm.state, target, msg);
        end
    endtask

    task press_start;
        begin
            btnC = 1'b1;
            cycles(8);
        end
    endtask

    task release_start;
        begin
            btnC = 1'b0;
            cycles(8);
        end
    endtask

    task tap_start;
        begin
            press_start;
            release_start;
        end
    endtask

    task tap_react;
        begin
            btnU = 1'b1;
            cycles(8);
            btnU = 1'b0;
            cycles(8);
        end
    endtask

    task wait_ms_ticks;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1) begin
                @(posedge dut.u_main_fsm.ms_tick);
                #1;
            end
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        btnC = 1'b0;
        btnU = 1'b0;
        btnD = 1'b0;

        apply_board_reset;
        tb_check_eq32(dut.u_main_fsm.u_fsm.state, S_IDLE, "board reset enters IDLE");
        tb_check_eq32(led, 16'h0000, "LEDs off in IDLE");
        tb_check_eq1(dp, 1'b1, "decimal point off at board top");

        saw_an0 = 0;
        saw_an1 = 0;
        saw_an2 = 0;
        saw_an3 = 0;
        for (i = 0; i < 100; i = i + 1) begin
            cycle;
            if (an == 4'b1110) saw_an0 = 1;
            if (an == 4'b1101) saw_an1 = 1;
            if (an == 4'b1011) saw_an2 = 1;
            if (an == 4'b0111) saw_an3 = 1;
        end
        tb_check_true(saw_an0 && saw_an1 && saw_an2 && saw_an3, "all seven-segment anodes scan");

        tap_start;
        wait_for_state(S_WAIT_RANDOM, 200000, "START button enters WAIT_RANDOM through top");
        wait_for_state(S_PROMPT, 100000, "top reaches PROMPT after random wait");
        tb_check_eq32(led, 16'hFFFF, "LEDs all on in PROMPT");
        tb_check_true((vga_r !== 4'h0) || (vga_g !== 4'h0) || (vga_b !== 4'h0) || (vga_hs !== 1'b1) || (vga_vs !== 1'b1),
                      "VGA outputs are active after prompt");

        wait_ms_ticks(150);
        tap_react;
        wait_for_state(S_SHOW_RESULT, 200000, "REACT button enters result through top");
        tb_check_eq32(led, 16'h0000, "LEDs off after result");
        tb_check_eq1(dut.u_main_fsm.u_fsm.last_fail, 1'b0, "top-level normal reaction valid");

        tap_start;
        wait_for_state(S_SHOW_AVG, 200000, "top START result to AVG");
        tap_start;
        wait_for_state(S_WAIT_RANDOM, 200000, "top START AVG to next WAIT_RANDOM");

        saw_hs_low = 0;
        for (i = 0; i < 5000; i = i + 1) begin
            cycle;
            if (dut.vga_hs_raw == 1'b0)
                saw_hs_low = 1;
        end
        tb_check_true(saw_hs_low, "top internal VGA hsync toggles low");

        saw_vs_low = 0;
        for (i = 0; (i < 1700000) && !saw_vs_low; i = i + 1) begin
            cycle;
            if (dut.vga_vs_raw == 1'b0)
                saw_vs_low = 1;
        end
        tb_check_true(saw_vs_low, "top internal VGA vsync toggles low within sampled frame");

        tb_finish("tb_basys3_top");
    end
endmodule
