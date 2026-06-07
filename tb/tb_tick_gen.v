`timescale 1ns/1ps

module tb_tick_gen;
    reg clk;
    reg rst_n;
    wire ms_tick;
    wire scan_tick;

    integer errors;
    integer checks;
    integer cycle_count;
    integer ms_count;
    integer scan_count;

    tick_gen #(
        .MS_DIV(5),
        .SCAN_DIV(3)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .ms_tick(ms_tick),
        .scan_tick(scan_tick)
    );

    `include "tb_common.vh"

    initial clk = 1'b0;
    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (rst_n) begin
            if (ms_tick)
                ms_count = ms_count + 1;
            if (scan_tick)
                scan_count = scan_count + 1;
        end
    end

    task cycle;
        begin
            @(posedge clk);
            cycle_count = cycle_count + 1;
            #1;
        end
    endtask

    task apply_reset;
        begin
            rst_n = 1'b0;
            cycle_count = 0;
            ms_count = 0;
            scan_count = 0;
            repeat (3) cycle;
            rst_n = 1'b1;
            #1;
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq1(ms_tick, 1'b0, "ms_tick low after reset release");
        tb_check_eq1(scan_tick, 1'b0, "scan_tick low after reset release");

        cycle; tb_check_eq1(ms_tick, 1'b0, "ms tick not early at cycle 1");
        cycle; tb_check_eq1(scan_tick, 1'b0, "scan tick not early at cycle 2");
        cycle; tb_check_eq1(scan_tick, 1'b1, "scan tick at SCAN_DIV cycle 3");
        cycle; tb_check_eq1(scan_tick, 1'b0, "scan tick is one cycle");
        cycle; tb_check_eq1(ms_tick, 1'b1, "ms tick at MS_DIV cycle 5");
        tb_check_eq1(scan_tick, 1'b0, "scan tick not coincident at cycle 5");
        cycle; tb_check_eq1(ms_tick, 1'b0, "ms tick is one cycle");
        tb_check_eq1(scan_tick, 1'b1, "second scan tick at cycle 6");

        ms_count = 0;
        scan_count = 0;
        repeat (30) cycle;
        tb_check_eq32(ms_count, 6, "30 active cycles produce 6 ms ticks with MS_DIV 5");
        tb_check_eq32(scan_count, 10, "30 active cycles produce 10 scan ticks with SCAN_DIV 3");

        rst_n = 1'b0;
        repeat (2) cycle;
        tb_check_eq1(ms_tick, 1'b0, "reset clears ms_tick immediately");
        tb_check_eq1(scan_tick, 1'b0, "reset clears scan_tick immediately");
        rst_n = 1'b1;
        cycle; cycle; cycle;
        tb_check_eq1(scan_tick, 1'b1, "scan counter restarts after reset");

        tb_finish("tb_tick_gen");
    end
endmodule
