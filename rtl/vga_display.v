// -----------------------------------------------------------------------------
// VGA display content generator
//
// Shows reaction-tester game state as text on screen:
//   ----  (waiting)      ||||  (react now!)     FAIL  (too early/slow)
//   350 ms  (result)      AVG 283  (average page)
//
// === USER CUSTOMIZATION GUIDE ===
// To change what the VGA shows:
//   1. Modify the "main text" strings in the MAIN_CHARS case block
//   2. Modify colors in the COLOR localparam block
//   3. Font ROM at bottom of file — add glyphs if you need new characters
// =================================
// -----------------------------------------------------------------------------
module vga_display (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        pixel_stb,
    input  wire [10:0] hcount,
    input  wire [10:0] vcount,
    input  wire        h_active,
    input  wire        v_active,

    input  wire [2:0]  disp_mode,
    input  wire [12:0] disp_value_ms,
    input  wire [12:0] avg_ms,
    input  wire [1:0]  avg_count,

    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b
);
    // ──────────────────────────────────────────────────────────
    // Custom character encoding (5-bit)
    // ──────────────────────────────────────────────────────────
    localparam [4:0] C_0 = 5'd0,  C_1 = 5'd1,  C_2 = 5'd2,  C_3 = 5'd3;
    localparam [4:0] C_4 = 5'd4,  C_5 = 5'd5,  C_6 = 5'd6,  C_7 = 5'd7;
    localparam [4:0] C_8 = 5'd8,  C_9 = 5'd9;
    localparam [4:0] C_DASH = 5'd10;
    localparam [4:0] C_B    = 5'd11;   // 'B'
    localparam [4:0] C_F    = 5'd12;
    localparam [4:0] C_A    = 5'd13;
    localparam [4:0] C_I    = 5'd14;
    localparam [4:0] C_L    = 5'd15;
    localparam [4:0] C_V    = 5'd16;
    localparam [4:0] C_G    = 5'd17;
    localparam [4:0] C_M    = 5'd18;
    localparam [4:0] C_S    = 5'd19;
    localparam [4:0] C_C    = 5'd20;   // 'C'
    localparam [4:0] C_SPACE = 5'd21;
    localparam [4:0] C_R    = 5'd22;
    localparam [4:0] C_E    = 5'd23;
    localparam [4:0] C_T    = 5'd24;
    localparam [4:0] C_P    = 5'd25;
    localparam [4:0] C_U    = 5'd26;
    localparam [4:0] C_N    = 5'd27;
    localparam [4:0] C_D    = 5'd28;
    localparam [4:0] C_W    = 5'd29;   // 'W'
    localparam [4:0] C_EXCL = 5'd30;   // '!'
    localparam [4:0] C_DOT  = 5'd31;   // '.'

    // Display mode codes (mirrored from main_fsm / reaction_fsm)
    localparam [2:0] DM_DASH  = 3'd0;
    localparam [2:0] DM_BAR   = 3'd1;
    localparam [2:0] DM_FAIL  = 3'd2;
    localparam [2:0] DM_VALUE = 3'd3;
    localparam [2:0] DM_AVG   = 3'd4;
    localparam [2:0] DM_IDLE  = 3'd5;

    // ──────────────────────────────────────────────────────────
    // Color palette — modify these to change look
    // ──────────────────────────────────────────────────────────
    // Full-screen background colors (changed per mode)
    localparam [11:0] COLOR_BG_WAIT   = {4'h6, 4'h9, 4'hF};  // light blue
    localparam [11:0] COLOR_BG_GO     = {4'hF, 4'h0, 4'h0};  // bright red
    localparam [11:0] COLOR_BG_FAIL   = {4'h8, 4'h0, 4'h0};  // dark red
    localparam [11:0] COLOR_BG_RESULT = {4'h6, 4'hE, 4'h6};  // light green
    localparam [11:0] COLOR_BG_AVG    = {4'h6, 4'hE, 4'h6};  // light green

    localparam [11:0] COLOR_FG_WAIT   = {4'hF, 4'hF, 4'hF};  // white on light blue
    localparam [11:0] COLOR_FG_GO     = {4'hF, 4'hF, 4'h0};  // yellow on red
    localparam [11:0] COLOR_FG_FAIL   = {4'hF, 4'h0, 4'h0};  // bright red
    localparam [11:0] COLOR_FG_RESULT = {4'h0, 4'h0, 4'h0};  // black on light green
    localparam [11:0] COLOR_FG_AVG    = {4'h0, 4'h0, 4'h0};  // black on light green

    // ──────────────────────────────────────────────────────────
    // Layout geometry
    // ──────────────────────────────────────────────────────────
    // Main display: 3x scale chars (24x24 px), dynamic horizontal centering
    localparam MAIN_CHAR_W = 24;           // pixels per char (8*3)
    localparam MAIN_CHAR_H = 24;
    localparam MAIN_MAX_SLOTS = 20;           // array dimension (must be constant)
    wire [10:0] main_px_w;                    // dynamic: main_len * 16
    wire [10:0] main_left;                    // dynamic: (640 - content_width) / 2
    localparam MAIN_TOP    = 200;          // top of main area

    // ──────────────────────────────────────────────────────────
    // BCD digit extraction
    // ──────────────────────────────────────────────────────────
    wire [3:0] val_1000, val_100, val_10, val_1;
    wire [3:0] avg_1000, avg_100, avg_10, avg_1;
    wire [12:0] val_ms;
    wire [12:0] a_ms;

    assign val_ms = disp_value_ms;
    assign a_ms   = avg_ms;

    assign val_1000 = val_ms / 13'd1000;
    assign val_100  = (val_ms % 13'd1000) / 13'd100;
    assign val_10   = (val_ms % 13'd100) / 13'd10;
    assign val_1    = val_ms % 13'd10;

    assign avg_1000 = a_ms / 13'd1000;
    assign avg_100  = (a_ms % 13'd1000) / 13'd100;
    assign avg_10   = (a_ms % 13'd100) / 13'd10;
    assign avg_1    = a_ms % 13'd10;

    wire [3:0] cnt_digit;
    assign cnt_digit = {2'b0, avg_count};  // 0-3 as 4-bit decimal digit

    // ──────────────────────────────────────────────────────────
    // Character grid coordinates
    // ──────────────────────────────────────────────────────────
    wire [6:0] main_col;  // character column within main area
    wire [5:0] main_row;
    wire [2:0] font_col;  // pixel column within font glyph
    wire [2:0] font_row;
    wire       in_main;   // pixel is in main display area

    // Computed only when in visible region to save power (synthesis no-op)
    assign main_col  = (hcount >= main_left) ? (hcount - main_left) / MAIN_CHAR_W : 7'd0;
    assign main_row  = (vcount >= MAIN_TOP)  ? (vcount - MAIN_TOP)  / MAIN_CHAR_H : 6'd0;
    assign font_col  = (hcount >= main_left) ? ((hcount - main_left) % MAIN_CHAR_W) / 8'd3 : 3'd0;
    assign font_row  = (vcount >= MAIN_TOP)  ? ((vcount - MAIN_TOP)  % MAIN_CHAR_H) / 8'd3 : 3'd0;
    assign in_main   = h_active && v_active &&
                       (hcount >= main_left) && (hcount < main_left + main_px_w) &&
                       (vcount >= MAIN_TOP)  && (vcount < MAIN_TOP + MAIN_CHAR_H);

    // ──────────────────────────────────────────────────────────
    // Main display character selection (per slot)
    // ──────────────────────────────────────────────────────────
    reg [4:0] main_chars [0:MAIN_MAX_SLOTS-1];
    reg [4:0] main_len;    // number of characters actually used (max 20)
    reg [11:0] main_fg, main_bg, default_bg;

    // Dynamic horizontal centering: content width = main_len * MAIN_CHAR_W
    assign main_px_w = {7'd0, main_len} * MAIN_CHAR_W;
    assign main_left  = (11'd640 - main_px_w) / 11'd2;

    always @(*) begin
        // Default all slots to space
        main_chars[0]  = C_SPACE;
        main_chars[1]  = C_SPACE;
        main_chars[2]  = C_SPACE;
        main_chars[3]  = C_SPACE;
        main_chars[4]  = C_SPACE;
        main_chars[5]  = C_SPACE;
        main_chars[6]  = C_SPACE;
        main_chars[7]  = C_SPACE;
        main_chars[8]  = C_SPACE;
        main_chars[9]  = C_SPACE;
        main_chars[10] = C_SPACE;
        main_chars[11] = C_SPACE;
        main_chars[12] = C_SPACE;
        main_chars[13] = C_SPACE;
        main_chars[14] = C_SPACE;
        main_chars[15] = C_SPACE;
        main_chars[16] = C_SPACE;
        main_chars[17] = C_SPACE;
        main_chars[18] = C_SPACE;
        main_chars[19] = C_SPACE;
        main_len    = 4'd0;
        main_fg     = COLOR_FG_WAIT;
        main_bg     = COLOR_BG_WAIT;
        default_bg  = COLOR_BG_WAIT;

        case (disp_mode)
            DM_IDLE: begin
                // "PRESS BTNC TO START!" (20 chars)
                main_chars[0]  = C_P;
                main_chars[1]  = C_R;
                main_chars[2]  = C_E;
                main_chars[3]  = C_S;
                main_chars[4]  = C_S;
                main_chars[5]  = C_SPACE;
                main_chars[6]  = C_B;
                main_chars[7]  = C_T;
                main_chars[8]  = C_N;
                main_chars[9]  = C_C;
                main_chars[10] = C_SPACE;
                main_chars[11] = C_T;
                main_chars[12] = C_0;     // 'O'
                main_chars[13] = C_SPACE;
                main_chars[14] = C_S;
                main_chars[15] = C_T;
                main_chars[16] = C_A;
                main_chars[17] = C_R;
                main_chars[18] = C_T;
                main_chars[19] = C_EXCL;
                main_len    = 5'd20;
                main_fg     = COLOR_FG_WAIT;
                main_bg     = COLOR_BG_WAIT;
                default_bg  = COLOR_BG_WAIT;
            end
            DM_DASH: begin
                // "WAIT..." (7 chars)
                main_chars[0] = C_W;
                main_chars[1] = C_A;
                main_chars[2] = C_I;
                main_chars[3] = C_T;
                main_chars[4] = C_DOT;
                main_chars[5] = C_DOT;
                main_chars[6] = C_DOT;
                main_len    = 4'd7;
                main_fg     = COLOR_FG_WAIT;
                main_bg     = COLOR_BG_WAIT;
                default_bg  = COLOR_BG_WAIT;
            end
            DM_BAR: begin
                // "PRESS BTNU!!!" (13 chars)
                main_chars[0]  = C_P;
                main_chars[1]  = C_R;
                main_chars[2]  = C_E;
                main_chars[3]  = C_S;
                main_chars[4]  = C_S;
                main_chars[5]  = C_SPACE;
                main_chars[6]  = C_B;
                main_chars[7]  = C_T;
                main_chars[8]  = C_N;
                main_chars[9]  = C_U;
                main_chars[10] = C_EXCL;
                main_chars[11] = C_EXCL;
                main_chars[12] = C_EXCL;
                main_len    = 4'd13;
                main_fg     = COLOR_FG_GO;
                main_bg     = COLOR_BG_GO;
                default_bg  = COLOR_BG_GO;
            end
            DM_FAIL: begin
                // "FAIL" (4 chars)
                main_chars[0] = C_F;
                main_chars[1] = C_A;
                main_chars[2] = C_I;
                main_chars[3] = C_L;
                main_len    = 4'd4;
                main_fg     = COLOR_FG_FAIL;
                main_bg     = COLOR_BG_FAIL;
                default_bg  = COLOR_BG_FAIL;
            end
            DM_VALUE: begin
                // " ddd MS" (ddd = reaction time)
                main_chars[0] = (val_1000 != 4'd0) ? val_1000[3:0] : C_SPACE;
                main_chars[1] = (val_1000 != 4'd0 || val_100 != 4'd0) ? val_100[3:0] : C_SPACE;
                main_chars[2] = (val_1000 != 4'd0 || val_100 != 4'd0 || val_10 != 4'd0) ? val_10[3:0] : C_SPACE;
                main_chars[3] = val_1[3:0];
                main_chars[4] = C_SPACE;
                main_chars[5] = C_M;
                main_chars[6] = C_S;
                main_chars[7] = C_SPACE;
                main_len    = 4'd8;
                main_fg     = COLOR_FG_RESULT;
                main_bg     = COLOR_BG_RESULT;
                default_bg  = COLOR_BG_RESULT;
            end
            DM_AVG: begin
                // "AVG ddd"
                main_chars[0] = C_A;
                main_chars[1] = C_V;
                main_chars[2] = C_G;
                main_chars[3] = C_SPACE;
                main_chars[4] = (avg_1000 != 4'd0) ? avg_1000[3:0] : C_SPACE;
                main_chars[5] = (avg_1000 != 4'd0 || avg_100 != 4'd0) ? avg_100[3:0] : C_SPACE;
                main_chars[6] = (avg_1000 != 4'd0 || avg_100 != 4'd0 || avg_10 != 4'd0) ? avg_10[3:0] : C_SPACE;
                main_chars[7] = avg_1[3:0];
                main_chars[8]  = C_SPACE;
                main_chars[9]  = C_M;
                main_chars[10] = C_S;
                main_len    = 4'd11;
                main_fg     = COLOR_FG_AVG;
                main_bg     = COLOR_BG_AVG;
                default_bg  = COLOR_BG_AVG;
            end
            default: begin
                main_chars[0] = C_DASH;
                main_chars[1] = C_DASH;
                main_chars[2] = C_DASH;
                main_chars[3] = C_DASH;
                main_len    = 4'd4;
                default_bg  = COLOR_BG_WAIT;
            end
        endcase
    end

    // ──────────────────────────────────────────────────────────
    // Font ROM lookup function
    // ──────────────────────────────────────────────────────────
    function [7:0] font_glyph;
        input [4:0] code;
        input [2:0] row;
        begin
            case (code)
                C_0: case (row)                    // '0'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h66;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_1: case (row)                    // '1'
                    3'd0: font_glyph = 8'h18;
                    3'd1: font_glyph = 8'h38;
                    3'd2: font_glyph = 8'h18;
                    3'd3: font_glyph = 8'h18;
                    3'd4: font_glyph = 8'h18;
                    3'd5: font_glyph = 8'h18;
                    3'd6: font_glyph = 8'h7E;
                    default: font_glyph = 8'h00;
                endcase
                C_2: case (row)                    // '2'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h06;
                    3'd3: font_glyph = 8'h0C;
                    3'd4: font_glyph = 8'h18;
                    3'd5: font_glyph = 8'h30;
                    3'd6: font_glyph = 8'h7E;
                    default: font_glyph = 8'h00;
                endcase
                C_3: case (row)                    // '3'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h06;
                    3'd3: font_glyph = 8'h1C;
                    3'd4: font_glyph = 8'h06;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_4: case (row)                    // '4'
                    3'd0: font_glyph = 8'h0C;
                    3'd1: font_glyph = 8'h1C;
                    3'd2: font_glyph = 8'h2C;
                    3'd3: font_glyph = 8'h4C;
                    3'd4: font_glyph = 8'h7E;
                    3'd5: font_glyph = 8'h0C;
                    3'd6: font_glyph = 8'h0C;
                    default: font_glyph = 8'h00;
                endcase
                C_5: case (row)                    // '5'
                    3'd0: font_glyph = 8'h7E;
                    3'd1: font_glyph = 8'h60;
                    3'd2: font_glyph = 8'h7C;
                    3'd3: font_glyph = 8'h06;
                    3'd4: font_glyph = 8'h06;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_6: case (row)                    // '6'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h60;
                    3'd2: font_glyph = 8'h7C;
                    3'd3: font_glyph = 8'h66;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_7: case (row)                    // '7'
                    3'd0: font_glyph = 8'h7E;
                    3'd1: font_glyph = 8'h06;
                    3'd2: font_glyph = 8'h0C;
                    3'd3: font_glyph = 8'h18;
                    3'd4: font_glyph = 8'h30;
                    3'd5: font_glyph = 8'h30;
                    3'd6: font_glyph = 8'h30;
                    default: font_glyph = 8'h00;
                endcase
                C_8: case (row)                    // '8'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h3C;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_9: case (row)                    // '9'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h3E;
                    3'd4: font_glyph = 8'h06;
                    3'd5: font_glyph = 8'h06;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_DASH: case (row)                 // '-'
                    3'd0: font_glyph = 8'h00;
                    3'd1: font_glyph = 8'h00;
                    3'd2: font_glyph = 8'h00;
                    3'd3: font_glyph = 8'h7E;
                    3'd4: font_glyph = 8'h00;
                    3'd5: font_glyph = 8'h00;
                    3'd6: font_glyph = 8'h00;
                    default: font_glyph = 8'h00;
                endcase
                C_B: case (row)                    // 'B'
                    3'd0: font_glyph = 8'h7C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h7C;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h7C;
                    default: font_glyph = 8'h00;
                endcase
                C_F: case (row)                    // 'F'
                    3'd0: font_glyph = 8'h7E;
                    3'd1: font_glyph = 8'h60;
                    3'd2: font_glyph = 8'h60;
                    3'd3: font_glyph = 8'h7C;
                    3'd4: font_glyph = 8'h60;
                    3'd5: font_glyph = 8'h60;
                    3'd6: font_glyph = 8'h60;
                    default: font_glyph = 8'h00;
                endcase
                C_A: case (row)                    // 'A'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h7E;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h66;
                    default: font_glyph = 8'h00;
                endcase
                C_I: case (row)                    // 'I'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h18;
                    3'd2: font_glyph = 8'h18;
                    3'd3: font_glyph = 8'h18;
                    3'd4: font_glyph = 8'h18;
                    3'd5: font_glyph = 8'h18;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_L: case (row)                    // 'L'
                    3'd0: font_glyph = 8'h60;
                    3'd1: font_glyph = 8'h60;
                    3'd2: font_glyph = 8'h60;
                    3'd3: font_glyph = 8'h60;
                    3'd4: font_glyph = 8'h60;
                    3'd5: font_glyph = 8'h60;
                    3'd6: font_glyph = 8'h7E;
                    default: font_glyph = 8'h00;
                endcase
                C_V: case (row)                    // 'V'
                    3'd0: font_glyph = 8'h66;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h66;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h3C;
                    3'd6: font_glyph = 8'h18;
                    default: font_glyph = 8'h00;
                endcase
                C_G: case (row)                    // 'G'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h60;
                    3'd3: font_glyph = 8'h6E;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_M: case (row)                    // 'M'
                    3'd0: font_glyph = 8'hC6;
                    3'd1: font_glyph = 8'hEE;
                    3'd2: font_glyph = 8'hFE;
                    3'd3: font_glyph = 8'hD6;
                    3'd4: font_glyph = 8'hC6;
                    3'd5: font_glyph = 8'hC6;
                    3'd6: font_glyph = 8'hC6;
                    default: font_glyph = 8'h00;
                endcase
                C_S: case (row)                    // 'S'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h60;
                    3'd3: font_glyph = 8'h3C;
                    3'd4: font_glyph = 8'h06;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_C: case (row)                    // 'C'
                    3'd0: font_glyph = 8'h3C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h60;
                    3'd3: font_glyph = 8'h60;
                    3'd4: font_glyph = 8'h60;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_R: case (row)                    // 'R'
                    3'd0: font_glyph = 8'h7C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h7C;
                    3'd4: font_glyph = 8'h68;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h66;
                    default: font_glyph = 8'h00;
                endcase
                C_E: case (row)                    // 'E'
                    3'd0: font_glyph = 8'h7E;
                    3'd1: font_glyph = 8'h60;
                    3'd2: font_glyph = 8'h60;
                    3'd3: font_glyph = 8'h7C;
                    3'd4: font_glyph = 8'h60;
                    3'd5: font_glyph = 8'h60;
                    3'd6: font_glyph = 8'h7E;
                    default: font_glyph = 8'h00;
                endcase
                C_T: case (row)                    // 'T'
                    3'd0: font_glyph = 8'h7E;
                    3'd1: font_glyph = 8'h18;
                    3'd2: font_glyph = 8'h18;
                    3'd3: font_glyph = 8'h18;
                    3'd4: font_glyph = 8'h18;
                    3'd5: font_glyph = 8'h18;
                    3'd6: font_glyph = 8'h18;
                    default: font_glyph = 8'h00;
                endcase
                C_P: case (row)                    // 'P'
                    3'd0: font_glyph = 8'h7C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h7C;
                    3'd4: font_glyph = 8'h60;
                    3'd5: font_glyph = 8'h60;
                    3'd6: font_glyph = 8'h60;
                    default: font_glyph = 8'h00;
                endcase
                C_U: case (row)                    // 'U'
                    3'd0: font_glyph = 8'h66;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h66;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h3C;
                    default: font_glyph = 8'h00;
                endcase
                C_N: case (row)                    // 'N'
                    3'd0: font_glyph = 8'h66;
                    3'd1: font_glyph = 8'h76;
                    3'd2: font_glyph = 8'h7E;
                    3'd3: font_glyph = 8'h6E;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h66;
                    default: font_glyph = 8'h00;
                endcase
                C_D: case (row)                    // 'D'
                    3'd0: font_glyph = 8'h7C;
                    3'd1: font_glyph = 8'h66;
                    3'd2: font_glyph = 8'h66;
                    3'd3: font_glyph = 8'h66;
                    3'd4: font_glyph = 8'h66;
                    3'd5: font_glyph = 8'h66;
                    3'd6: font_glyph = 8'h7C;
                    default: font_glyph = 8'h00;
                endcase
                C_W: case (row)                    // 'W'
                    3'd0: font_glyph = 8'hC6;
                    3'd1: font_glyph = 8'hC6;
                    3'd2: font_glyph = 8'hC6;
                    3'd3: font_glyph = 8'hD6;
                    3'd4: font_glyph = 8'hEE;
                    3'd5: font_glyph = 8'h6C;
                    3'd6: font_glyph = 8'h44;
                    default: font_glyph = 8'h00;
                endcase
                C_EXCL: case (row)                 // '!'
                    3'd0: font_glyph = 8'h18;
                    3'd1: font_glyph = 8'h18;
                    3'd2: font_glyph = 8'h18;
                    3'd3: font_glyph = 8'h18;
                    3'd4: font_glyph = 8'h18;
                    3'd5: font_glyph = 8'h00;
                    3'd6: font_glyph = 8'h18;
                    default: font_glyph = 8'h00;
                endcase
                C_DOT: case (row)                  // '.'
                    3'd0: font_glyph = 8'h00;
                    3'd1: font_glyph = 8'h00;
                    3'd2: font_glyph = 8'h00;
                    3'd3: font_glyph = 8'h00;
                    3'd4: font_glyph = 8'h00;
                    3'd5: font_glyph = 8'h00;
                    3'd6: font_glyph = 8'h18;
                    default: font_glyph = 8'h00;
                endcase
                default: begin                      // blank / space
                    font_glyph = 8'h00;
                end
            endcase
        end
    endfunction

    // ──────────────────────────────────────────────────────────
    // Pixel output
    // ──────────────────────────────────────────────────────────
    reg  [4:0]  cur_char;
    reg  [7:0]  cur_glyph;
    reg         pixel_on;
    reg  [11:0] fg_color;
    reg  [11:0] bg_color;
    wire [2:0]  bit_sel;

    // Bit-select: MSB of glyph is leftmost pixel (hcount%8==0)
    assign bit_sel = font_col;

    always @(*) begin
        vga_r = 4'h0;
        vga_g = 4'h0;
        vga_b = 4'h0;
        cur_char = C_SPACE;
        cur_glyph = 8'h00;
        pixel_on = 1'b0;
        fg_color = COLOR_FG_WAIT;
        bg_color = COLOR_BG_WAIT;

        if (!h_active || !v_active) begin
            // Blanking period: output black
            vga_r = 4'h0;
            vga_g = 4'h0;
            vga_b = 4'h0;
        end else if (in_main && main_col < main_len && main_row == 6'd0) begin
            // Main display area
            cur_char = main_chars[main_col];
            cur_glyph = font_glyph(cur_char, font_row);
            pixel_on = cur_glyph[3'd7 - bit_sel];
            fg_color = main_fg;
            bg_color = main_bg;

            if (pixel_on) begin
                {vga_r, vga_g, vga_b} = fg_color;
            end else begin
                {vga_r, vga_g, vga_b} = bg_color;
            end
        end else begin
            // Full-screen background follows disp_mode
            {vga_r, vga_g, vga_b} = default_bg;
        end
    end
endmodule
