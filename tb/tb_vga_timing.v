`timescale 1ns/1ps

module tb_vga_timing;
    reg clk;
    reg rst_n;
    reg pixel_stb;
    wire hsync;
    wire vsync;
    wire h_active;
    wire v_active;
    wire [10:0] hcount;
    wire [10:0] vcount;

    integer errors;
    integer checks;
    integer pix;
    integer line;
    integer frame_index;
    reg [10:0] hold_h;
    reg [10:0] hold_v;
    reg hold_hs;
    reg hold_vs;

    vga_timing dut (
        .clk(clk),
        .rst_n(rst_n),
        .pixel_stb(pixel_stb),
        .hsync(hsync),
        .vsync(vsync),
        .h_active(h_active),
        .v_active(v_active),
        .hcount(hcount),
        .vcount(vcount)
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

    task pixel_step;
        begin
            pixel_stb = 1'b1;
            cycle;
            pixel_stb = 1'b0;
            cycle;
        end
    endtask

    task apply_reset;
        begin
            rst_n = 1'b0;
            pixel_stb = 1'b0;
            repeat (4) cycle;
            rst_n = 1'b1;
            cycle;
        end
    endtask

    task check_current_timing;
        input [1023:0] label_text;
        begin
            tb_check_eq1(h_active, (hcount < 11'd640), {label_text, " h_active"});
            tb_check_eq1(v_active, (vcount < 11'd480), {label_text, " v_active"});
            tb_check_eq1(hsync, ~((hcount >= 11'd656) && (hcount < 11'd752)), {label_text, " hsync"});
            tb_check_eq1(vsync, ~((vcount >= 11'd490) && (vcount < 11'd492)), {label_text, " vsync"});
        end
    endtask

    task advance_to;
        input [10:0] target_h;
        input [10:0] target_v;
        input integer max_pixels;
        input [1023:0] msg;
        integer n;
        begin
            n = 0;
            while (((hcount !== target_h) || (vcount !== target_v)) && (n < max_pixels)) begin
                pixel_step;
                n = n + 1;
            end
            tb_check_true((hcount == target_h) && (vcount == target_v), msg);
        end
    endtask

    task advance_to_quiet;
        input [10:0] target_h;
        input [10:0] target_v;
        input integer max_pixels;
        integer n;
        begin
            n = 0;
            while (((hcount !== target_h) || (vcount !== target_v)) && (n < max_pixels)) begin
                pixel_step;
                n = n + 1;
            end
            if (!((hcount == target_h) && (vcount == target_v))) begin
                errors = errors + 1;
                $display("[FAIL] quiet advance timeout to h=%0d v=%0d at t=%0t", target_h, target_v, $time);
            end
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        apply_reset;

        tb_check_eq32(hcount, 0, "reset hcount zero");
        tb_check_eq32(vcount, 0, "reset vcount zero");
        tb_check_eq1(hsync, 1'b1, "reset hsync high");
        tb_check_eq1(vsync, 1'b1, "reset vsync high");
        tb_check_eq1(h_active, 1'b0, "reset h_active low");
        tb_check_eq1(v_active, 1'b0, "reset v_active low");

        hold_h = hcount;
        hold_v = vcount;
        hold_hs = hsync;
        hold_vs = vsync;
        repeat (5) cycle;
        tb_check_eq32(hcount, hold_h, "pixel_stb low holds hcount");
        tb_check_eq32(vcount, hold_v, "pixel_stb low holds vcount");
        tb_check_eq1(hsync, hold_hs, "pixel_stb low holds hsync");
        tb_check_eq1(vsync, hold_vs, "pixel_stb low holds vsync");

        pixel_step;
        tb_check_eq32(hcount, 1, "first pixel step increments hcount");
        tb_check_eq32(vcount, 0, "first pixel step keeps vcount");
        check_current_timing("after first pixel");

        advance_to(11'd639, 11'd0, 1000, "reach last active horizontal pixel");
        tb_check_eq1(h_active, 1'b1, "h_active still high at hcount 639");
        pixel_step;
        tb_check_eq32(hcount, 640, "hcount reaches first horizontal blanking pixel");
        tb_check_eq1(h_active, 1'b1, "h_active reflects previous hcount for one registered cycle");
        pixel_step;
        tb_check_eq32(hcount, 641, "hcount advances in blanking");
        tb_check_eq1(h_active, 1'b0, "h_active low after entering blanking");

        advance_to(11'd656, 11'd0, 1000, "reach hsync start hcount");
        pixel_step;
        tb_check_eq1(hsync, 1'b0, "hsync low after start boundary registered");
        advance_to(11'd752, 11'd0, 1000, "reach hsync end hcount");
        pixel_step;
        tb_check_eq1(hsync, 1'b1, "hsync high after end boundary registered");

        advance_to(11'd799, 11'd0, 1000, "reach last pixel of first line");
        pixel_step;
        tb_check_eq32(hcount, 0, "hcount wraps after 799");
        tb_check_eq32(vcount, 1, "vcount increments after h wrap");

        for (line = 1; line < 480; line = line + 1)
            advance_to_quiet(11'd0, line[10:0], 1000);
        tb_check_eq32(vcount, 479, "reach last active vertical line");
        tb_check_eq1(v_active, 1'b1, "v_active high at line 479");
        advance_to(11'd0, 11'd480, 2000, "reach first vertical blanking line");
        pixel_step;
        tb_check_eq1(v_active, 1'b0, "v_active low after vertical blanking registered");

        advance_to(11'd0, 11'd490, 20000, "reach vsync start line");
        pixel_step;
        tb_check_eq1(vsync, 1'b0, "vsync low after start boundary registered");
        advance_to(11'd0, 11'd492, 20000, "reach vsync end line");
        pixel_step;
        tb_check_eq1(vsync, 1'b1, "vsync high after end boundary registered");

        advance_to(11'd799, 11'd524, 500000, "reach last pixel of frame");
        pixel_step;
        tb_check_eq32(hcount, 0, "hcount wraps at frame end");
        tb_check_eq32(vcount, 0, "vcount wraps at frame end");
        pixel_step;

        for (frame_index = 0; frame_index < 20; frame_index = frame_index + 1) begin
            check_current_timing("spot timing check after wrap");
            pixel_step;
        end

        tb_finish("tb_vga_timing");
    end
endmodule
