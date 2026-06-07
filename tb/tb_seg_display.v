`timescale 1ns/1ps

module tb_seg_display;
    reg clk;
    reg rst_n;
    reg scan_tick;
    reg [19:0] digit_codes;
    reg [4:0] code;
    wire [6:0] dec_seg;
    wire [3:0] an;
    wire [6:0] mux_seg;
    wire dp;

    integer errors;
    integer checks;

    seg_decode u_decode (
        .code(code),
        .seg(dec_seg)
    );

    seg_mux_driver u_mux (
        .clk(clk),
        .rst_n(rst_n),
        .scan_tick(scan_tick),
        .digit_codes(digit_codes),
        .an(an),
        .seg(mux_seg),
        .dp(dp)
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

    task pulse_scan;
        begin
            scan_tick = 1'b1;
            cycle;
            scan_tick = 1'b0;
            cycle;
        end
    endtask

    task check_decode;
        input [4:0] in_code;
        input [6:0] expected;
        input [1023:0] msg;
        begin
            code = in_code;
            #1;
            tb_check_eq32({25'd0, dec_seg}, {25'd0, expected}, msg);
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        clk = 1'b0;
        rst_n = 1'b0;
        scan_tick = 1'b0;
        digit_codes = {5'd10, 5'd11, 5'd12, 5'd13};
        code = 5'd0;

        check_decode(5'd0,  7'b1000000, "decode digit 0");
        check_decode(5'd1,  7'b1111001, "decode digit 1 and bar approximation");
        check_decode(5'd2,  7'b0100100, "decode digit 2");
        check_decode(5'd3,  7'b0110000, "decode digit 3");
        check_decode(5'd4,  7'b0011001, "decode digit 4");
        check_decode(5'd5,  7'b0010010, "decode digit 5");
        check_decode(5'd6,  7'b0000010, "decode digit 6");
        check_decode(5'd7,  7'b1111000, "decode digit 7");
        check_decode(5'd8,  7'b0000000, "decode digit 8");
        check_decode(5'd9,  7'b0010000, "decode digit 9");
        check_decode(5'd10, 7'b0111111, "decode dash");
        check_decode(5'd11, 7'b1111001, "decode vertical bar as 1");
        check_decode(5'd12, 7'b0001110, "decode F");
        check_decode(5'd13, 7'b0001000, "decode a");
        check_decode(5'd14, 7'b1111011, "decode i");
        check_decode(5'd15, 7'b1000111, "decode L");
        check_decode(5'd31, 7'b1111111, "decode invalid as blank");

        repeat (3) cycle;
        rst_n = 1'b1;
        cycle;
        tb_check_eq32({28'd0, an}, 4'b1110, "mux starts at rightmost digit an0");
        tb_check_eq32({25'd0, mux_seg}, {25'd0, 7'b0001000}, "mux digit d0 code selected first");
        tb_check_eq1(dp, 1'b1, "decimal point off");

        pulse_scan;
        tb_check_eq32({28'd0, an}, 4'b1101, "mux advances to an1");
        tb_check_eq32({25'd0, mux_seg}, {25'd0, 7'b0001110}, "mux digit d1 code selected second");

        pulse_scan;
        tb_check_eq32({28'd0, an}, 4'b1011, "mux advances to an2");
        tb_check_eq32({25'd0, mux_seg}, {25'd0, 7'b1111001}, "mux digit d2 code selected third");

        pulse_scan;
        tb_check_eq32({28'd0, an}, 4'b0111, "mux advances to an3");
        tb_check_eq32({25'd0, mux_seg}, {25'd0, 7'b0111111}, "mux digit d3 code selected fourth");

        pulse_scan;
        tb_check_eq32({28'd0, an}, 4'b1110, "mux wraps to an0");

        rst_n = 1'b0;
        cycle;
        rst_n = 1'b1;
        cycle;
        tb_check_eq32({28'd0, an}, 4'b1110, "mux reset returns to an0");

        tb_finish("tb_seg_display");
    end
endmodule
