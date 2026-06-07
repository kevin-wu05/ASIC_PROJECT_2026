`timescale 1ns/1ps

module tb_rng_lfsr;
    reg clk;
    reg rst_n;
    wire [15:0] rnd_default;
    wire [15:0] rnd_zero_seed;
    wire [15:0] rnd_custom;

    integer errors;
    integer checks;
    integer i;
    integer changes;
    integer zero_hits;
    integer range_errors;
    reg [15:0] prev;
    reg [12:0] wait_ms;
    integer saw_500;
    integer saw_5000;

    rng_lfsr #(.SEED(16'h1ACE)) dut_default (
        .clk(clk),
        .rst_n(rst_n),
        .rnd(rnd_default)
    );

    rng_lfsr #(.SEED(16'h0000)) dut_zero_seed (
        .clk(clk),
        .rst_n(rst_n),
        .rnd(rnd_zero_seed)
    );

    rng_lfsr #(.SEED(16'hBEEF)) dut_custom (
        .clk(clk),
        .rst_n(rst_n),
        .rnd(rnd_custom)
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
            repeat (3) cycle;
        end
    endtask

    function [12:0] map_wait_ms;
        input [15:0] value;
        begin
            map_wait_ms = 13'd500 + (value % 16'd4501);
        end
    endfunction

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq32(rnd_default, 16'h1ACE, "default seed loads");
        tb_check_eq32(rnd_zero_seed, 16'h1ACE, "zero seed is replaced by safe seed");
        tb_check_eq32(rnd_custom, 16'hBEEF, "custom seed loads");
        rst_n = 1'b1;
        cycle;

        changes = 0;
        zero_hits = 0;
        range_errors = 0;
        prev = rnd_default;
        saw_500 = 0;
        saw_5000 = 0;
        for (i = 0; i < 1024; i = i + 1) begin
            cycle;
            if (rnd_default !== prev)
                changes = changes + 1;
            prev = rnd_default;
            if (rnd_default === 16'h0000)
                zero_hits = zero_hits + 1;
            wait_ms = map_wait_ms(rnd_default);
            if ((wait_ms < 13'd500) || (wait_ms > 13'd5000))
                range_errors = range_errors + 1;
            if (wait_ms == 13'd500)
                saw_500 = 1;
            if (wait_ms == 13'd5000)
                saw_5000 = 1;
        end
        tb_check_eq32(zero_hits, 0, "LFSR does not enter zero state in sampled run");
        tb_check_eq32(range_errors, 0, "all sampled mapped waits are inside 500..5000");
        tb_check_true(changes > 100, "LFSR changes frequently over 1024 cycles");
        tb_check_true(map_wait_ms(16'd0) == 13'd500, "mapping lower endpoint formula");
        tb_check_true(map_wait_ms(16'd4500) == 13'd5000, "mapping upper endpoint formula");
        tb_check_true(map_wait_ms(16'd4501) == 13'd500, "mapping wraps after 4500");

        rst_n = 1'b0;
        cycle;
        tb_check_eq32(rnd_default, 16'h1ACE, "reset reloads default seed");
        rst_n = 1'b1;
        cycle;
        tb_check_true(rnd_default !== 16'h1ACE, "LFSR advances after reset release");

        tb_finish("tb_rng_lfsr");
    end
endmodule
