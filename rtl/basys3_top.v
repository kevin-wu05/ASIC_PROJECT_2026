// -----------------------------------------------------------------------------
// Basys3 board wrapper
// - 绑定板级引脚命名（clk_100m / btnC / btnU / btnD）
// - 将板上按键语义映射为核心语义：
//     btnC -> START, btnU -> REACT, btnD -> RESET
// - main_fsm 内部复位采用低有效 rst_n，所以这里对 btnD 取反
// -----------------------------------------------------------------------------
module basys3_top (
    input  wire       clk_100m,
    input  wire       btnC,
    input  wire       btnU,
    input  wire       btnD,
    output wire [6:0] seg,
    output wire       dp,
    output wire [3:0] an,
    // VGA connector (12-bit RGB + sync)
    output reg  [3:0] vga_r,
    output reg  [3:0] vga_g,
    output reg  [3:0] vga_b,
    output reg        vga_hs,
    output reg        vga_vs,
    // LED array (LD0-LD15)
    output wire [15:0] led
);
    // Basys3 按键为高有效；核心 reset 为低有效
    wire rst_n;
    assign rst_n = ~btnD;

    // ── VGA section ──────────────────────────────────────────────
    // pixel_stb: 100 MHz / 4 ≈ 25 MHz pixel clock enable
    reg [1:0] pix_div;
    wire pixel_stb;
    assign pixel_stb = (pix_div == 2'd3);

    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n)
            pix_div <= 2'd0;
        else
            pix_div <= pix_div + 2'd1;
    end

    // VGA timing signals
    wire        vga_h_active, vga_v_active;
    wire [10:0] vga_hcount, vga_vcount;
    // Raw signals from VGA modules → pipelined together before pins
    wire [3:0]  vga_r_raw, vga_g_raw, vga_b_raw;
    wire        vga_hs_raw, vga_vs_raw;

    // Display content signals from main_fsm
    wire [2:0]  disp_mode;
    wire [12:0] disp_value_ms;
    wire [12:0] avg_ms;
    wire [1:0]  avg_count;

    main_fsm u_main_fsm (
        .clk_100m        (clk_100m),
        .rst_n           (rst_n),
        .btn_start       (btnC),
        .btn_react       (btnU),
        .seg             (seg),
        .dp              (dp),
        .an              (an),
        .vga_disp_mode   (disp_mode),
        .vga_disp_value_ms(disp_value_ms),
        .vga_avg_ms      (avg_ms),
        .vga_avg_count   (avg_count)
    );

    vga_timing #(
        .H_ACTIVE(640), .H_FP(16), .H_SYNC(96), .H_BP(48),
        .V_ACTIVE(480), .V_FP(10), .V_SYNC(2), .V_BP(33)
    ) u_vga_timing (
        .clk        (clk_100m),
        .rst_n      (rst_n),
        .pixel_stb  (pixel_stb),
        .hsync      (vga_hs_raw),
        .vsync      (vga_vs_raw),
        .h_active   (vga_h_active),
        .v_active   (vga_v_active),
        .hcount     (vga_hcount),
        .vcount     (vga_vcount)
    );

    vga_display u_vga_display (
        .clk           (clk_100m),
        .rst_n         (rst_n),
        .pixel_stb     (pixel_stb),
        .hcount        (vga_hcount),
        .vcount        (vga_vcount),
        .h_active      (vga_h_active),
        .v_active      (vga_v_active),
        .disp_mode     (disp_mode),
        .disp_value_ms (disp_value_ms),
        .avg_ms        (avg_ms),
        .avg_count     (avg_count),
        .vga_r         (vga_r_raw),
        .vga_g         (vga_g_raw),
        .vga_b         (vga_b_raw)
    );

    // ── VGA pipeline — all signals aligned, combinatorial glitches killed ──
    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n) begin
            vga_r  <= 4'h0;
            vga_g  <= 4'h0;
            vga_b  <= 4'h0;
            vga_hs <= 1'b1;
            vga_vs <= 1'b1;
        end else if (pixel_stb) begin
            vga_r  <= vga_r_raw;
            vga_g  <= vga_g_raw;
            vga_b  <= vga_b_raw;
            vga_hs <= vga_hs_raw;
            vga_vs <= vga_vs_raw;
        end
    end

    // ── LED: all ON during S_PROMPT (disp_mode == DM_BAR), OFF otherwise ──
    assign led = (disp_mode == 3'd1) ? 16'hFFFF : 16'h0000;
endmodule
