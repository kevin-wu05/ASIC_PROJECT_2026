`timescale 1ns/1ps

module tb_vga_display;
    localparam [2:0] DM_DASH  = 3'd0;
    localparam [2:0] DM_BAR   = 3'd1;
    localparam [2:0] DM_FAIL  = 3'd2;
    localparam [2:0] DM_VALUE = 3'd3;
    localparam [2:0] DM_AVG   = 3'd4;
    localparam [2:0] DM_IDLE  = 3'd5;

    localparam [4:0] C_0 = 5'd0;
    localparam [4:0] C_1 = 5'd1;
    localparam [4:0] C_2 = 5'd2;
    localparam [4:0] C_3 = 5'd3;
    localparam [4:0] C_4 = 5'd4;
    localparam [4:0] C_5 = 5'd5;
    localparam [4:0] C_6 = 5'd6;
    localparam [4:0] C_7 = 5'd7;
    localparam [4:0] C_8 = 5'd8;
    localparam [4:0] C_9 = 5'd9;
    localparam [4:0] C_DASH = 5'd10;
    localparam [4:0] C_B = 5'd11;
    localparam [4:0] C_F = 5'd12;
    localparam [4:0] C_A = 5'd13;
    localparam [4:0] C_I = 5'd14;
    localparam [4:0] C_L = 5'd15;
    localparam [4:0] C_V = 5'd16;
    localparam [4:0] C_G = 5'd17;
    localparam [4:0] C_M = 5'd18;
    localparam [4:0] C_S = 5'd19;
    localparam [4:0] C_C = 5'd20;
    localparam [4:0] C_SPACE = 5'd21;
    localparam [4:0] C_R = 5'd22;
    localparam [4:0] C_E = 5'd23;
    localparam [4:0] C_T = 5'd24;
    localparam [4:0] C_P = 5'd25;
    localparam [4:0] C_U = 5'd26;
    localparam [4:0] C_N = 5'd27;
    localparam [4:0] C_W = 5'd29;
    localparam [4:0] C_EXCL = 5'd30;
    localparam [4:0] C_DOT = 5'd31;

    reg clk;
    reg rst_n;
    reg pixel_stb;
    reg [10:0] hcount;
    reg [10:0] vcount;
    reg h_active;
    reg v_active;
    reg [2:0] disp_mode;
    reg [12:0] disp_value_ms;
    reg [12:0] avg_ms;
    reg [1:0] avg_count;
    wire [3:0] vga_r;
    wire [3:0] vga_g;
    wire [3:0] vga_b;

    integer errors;
    integer checks;
    integer fg_hits;
    integer col;
    integer row;
    wire [31:0] rgb_word;

    vga_display dut (
        .clk(clk),
        .rst_n(rst_n),
        .pixel_stb(pixel_stb),
        .hcount(hcount),
        .vcount(vcount),
        .h_active(h_active),
        .v_active(v_active),
        .disp_mode(disp_mode),
        .disp_value_ms(disp_value_ms),
        .avg_ms(avg_ms),
        .avg_count(avg_count),
        .vga_r(vga_r),
        .vga_g(vga_g),
        .vga_b(vga_b)
    );

    `include "tb_common.vh"

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task settle;
        begin
            #2;
        end
    endtask

    task set_pixel;
        input [10:0] x;
        input [10:0] y;
        input ha;
        input va;
        begin
            hcount = x;
            vcount = y;
            h_active = ha;
            v_active = va;
            settle;
        end
    endtask

    assign rgb_word = {20'd0, vga_r, vga_g, vga_b};

    function [3:0] thousands;
        input [12:0] value;
        begin
            thousands = value / 13'd1000;
        end
    endfunction

    function [3:0] hundreds;
        input [12:0] value;
        begin
            hundreds = (value % 13'd1000) / 13'd100;
        end
    endfunction

    function [3:0] tens;
        input [12:0] value;
        begin
            tens = (value % 13'd100) / 13'd10;
        end
    endfunction

    function [3:0] ones;
        input [12:0] value;
        begin
            ones = value % 13'd10;
        end
    endfunction

    task check_layout;
        input [2:0] mode;
        input [4:0] expected_len;
        input [10:0] expected_left;
        input [1023:0] msg;
        begin
            disp_mode = mode;
            settle;
            tb_check_eq32(dut.main_len, expected_len, {msg, " main_len"});
            tb_check_eq32(dut.main_px_w, expected_len * 24, {msg, " main_px_w"});
            tb_check_eq32(dut.main_left, expected_left, {msg, " main_left"});
            tb_check_true((dut.main_left + dut.main_px_w) <= 640, {msg, " text inside visible width"});
        end
    endtask

    task check_char;
        input integer index;
        input [4:0] expected;
        input [1023:0] msg;
        begin
            tb_check_eq32(dut.main_chars[index], expected, msg);
        end
    endtask

    task check_bg;
        input [2:0] mode;
        input [11:0] expected_rgb;
        input [1023:0] msg;
        begin
            disp_mode = mode;
            set_pixel(11'd10, 11'd10, 1'b1, 1'b1);
            tb_check_eq32(rgb_word, expected_rgb, {msg, " active background"});
            set_pixel(11'd700, 11'd10, 1'b0, 1'b1);
            tb_check_eq32(rgb_word, 0, {msg, " h blank black"});
            set_pixel(11'd10, 11'd500, 1'b1, 1'b0);
            tb_check_eq32(rgb_word, 0, {msg, " v blank black"});
        end
    endtask

    task count_foreground_hits;
        input [11:0] fg_rgb;
        input [10:0] left_x;
        input [10:0] top_y;
        input integer width;
        output integer hits;
        integer x;
        integer y;
        begin
            hits = 0;
            for (y = 0; y < 24; y = y + 1) begin
                for (x = 0; x < width; x = x + 1) begin
                    set_pixel(left_x + x[10:0], top_y + y[10:0], 1'b1, 1'b1);
                    if (rgb_word == fg_rgb)
                        hits = hits + 1;
                end
            end
        end
    endtask

    task check_value_chars;
        input [12:0] value;
        input [1023:0] msg;
        begin
            disp_mode = DM_VALUE;
            disp_value_ms = value;
            settle;
            check_char(0, (thousands(value) != 0) ? thousands(value) : C_SPACE, {msg, " value char thousands"});
            check_char(1, (thousands(value) != 0 || hundreds(value) != 0) ? hundreds(value) : C_SPACE, {msg, " value char hundreds"});
            check_char(2, (thousands(value) != 0 || hundreds(value) != 0 || tens(value) != 0) ? tens(value) : C_SPACE, {msg, " value char tens"});
            check_char(3, ones(value), {msg, " value char ones"});
            check_char(4, C_SPACE, {msg, " value space"});
            check_char(5, C_M, {msg, " value M"});
            check_char(6, C_S, {msg, " value S"});
        end
    endtask

    task check_avg_chars;
        input [12:0] value;
        input [1023:0] msg;
        begin
            disp_mode = DM_AVG;
            avg_ms = value;
            settle;
            check_char(0, C_A, {msg, " AVG A"});
            check_char(1, C_V, {msg, " AVG V"});
            check_char(2, C_G, {msg, " AVG G"});
            check_char(3, C_SPACE, {msg, " AVG space"});
            check_char(4, (thousands(value) != 0) ? thousands(value) : C_SPACE, {msg, " avg char thousands"});
            check_char(5, (thousands(value) != 0 || hundreds(value) != 0) ? hundreds(value) : C_SPACE, {msg, " avg char hundreds"});
            check_char(6, (thousands(value) != 0 || hundreds(value) != 0 || tens(value) != 0) ? tens(value) : C_SPACE, {msg, " avg char tens"});
            check_char(7, ones(value), {msg, " avg char ones"});
            check_char(9, C_M, {msg, " avg M"});
            check_char(10, C_S, {msg, " avg S"});
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        rst_n = 1'b1;
        pixel_stb = 1'b0;
        hcount = 0;
        vcount = 0;
        h_active = 1'b1;
        v_active = 1'b1;
        disp_mode = DM_IDLE;
        disp_value_ms = 0;
        avg_ms = 0;
        avg_count = 0;
        settle;

        check_layout(DM_IDLE,  5'd20, 11'd80,  "IDLE layout");
        check_layout(DM_DASH,  5'd7,  11'd236, "WAIT layout");
        check_layout(DM_BAR,   5'd13, 11'd164, "PROMPT layout");
        check_layout(DM_FAIL,  5'd4,  11'd272, "FAIL layout");
        check_layout(DM_VALUE, 5'd8,  11'd224, "VALUE layout");
        check_layout(DM_AVG,   5'd11, 11'd188, "AVG layout");

        disp_mode = DM_IDLE; settle;
        check_char(0, C_P, "IDLE char P");
        check_char(6, C_B, "IDLE char B");
        check_char(9, C_C, "IDLE char C");
        check_char(12, C_0, "IDLE uses zero glyph as O");
        check_char(19, C_EXCL, "IDLE ends with exclamation");

        disp_mode = DM_DASH; settle;
        check_char(0, C_W, "WAIT char W");
        check_char(1, C_A, "WAIT char A");
        check_char(2, C_I, "WAIT char I");
        check_char(3, C_T, "WAIT char T");
        check_char(4, C_DOT, "WAIT dot 1");
        check_char(6, C_DOT, "WAIT dot 3");

        disp_mode = DM_BAR; settle;
        check_char(0, C_P, "PROMPT char P");
        check_char(8, C_N, "PROMPT char N");
        check_char(9, C_U, "PROMPT char U");
        check_char(10, C_EXCL, "PROMPT exclamation 1");
        check_char(12, C_EXCL, "PROMPT exclamation 3");

        disp_mode = DM_FAIL; settle;
        check_char(0, C_F, "FAIL char F");
        check_char(1, C_A, "FAIL char A");
        check_char(2, C_I, "FAIL char I");
        check_char(3, C_L, "FAIL char L");

        check_bg(DM_IDLE,  12'h69F, "IDLE colors");
        check_bg(DM_DASH,  12'h69F, "WAIT colors");
        check_bg(DM_BAR,   12'hF00, "PROMPT colors");
        check_bg(DM_FAIL,  12'h800, "FAIL colors");
        check_bg(DM_VALUE, 12'h6E6, "VALUE colors");
        check_bg(DM_AVG,   12'h6E6, "AVG colors");

        disp_mode = DM_BAR;
        settle;
        count_foreground_hits(12'hFF0, dut.main_left, 11'd200, dut.main_px_w, fg_hits);
        tb_check_true(fg_hits > 0, "PROMPT text has yellow foreground pixels");

        disp_mode = DM_FAIL;
        settle;
        count_foreground_hits(12'hF00, dut.main_left, 11'd200, dut.main_px_w, fg_hits);
        tb_check_true(fg_hits > 0, "FAIL text has red foreground pixels");

        disp_mode = DM_VALUE;
        disp_value_ms = 13'd1234;
        settle;
        count_foreground_hits(12'h000, dut.main_left, 11'd200, dut.main_px_w, fg_hits);
        tb_check_true(fg_hits > 0, "VALUE text has black foreground pixels");

        check_value_chars(13'd0, "value 0");
        check_value_chars(13'd7, "value 7");
        check_value_chars(13'd99, "value 99");
        check_value_chars(13'd100, "value 100");
        check_value_chars(13'd999, "value 999");
        check_value_chars(13'd1000, "value 1000");
        check_value_chars(13'd5000, "value 5000");

        check_avg_chars(13'd0, "avg 0");
        check_avg_chars(13'd7, "avg 7");
        check_avg_chars(13'd99, "avg 99");
        check_avg_chars(13'd100, "avg 100");
        check_avg_chars(13'd999, "avg 999");
        check_avg_chars(13'd1000, "avg 1000");
        check_avg_chars(13'd5000, "avg 5000");

        disp_mode = 3'd7;
        settle;
        tb_check_eq32(dut.main_len, 4, "default invalid mode length");
        check_char(0, C_DASH, "default invalid char dash 0");
        check_char(3, C_DASH, "default invalid char dash 3");
        set_pixel(11'd10, 11'd10, 1'b1, 1'b1);
        tb_check_eq32(rgb_word, 12'h69F, "default invalid mode background wait color");

        tb_finish("tb_vga_display");
    end
endmodule
