// -----------------------------------------------------------------------------
// VGA timing generator — 640x480 @ 60Hz
//
// Uses pixel_stb (clock enable) to step counters:
//   100 MHz / 4 = 25 MHz pixel rate
//   Frame rate ≈ 25e6 / (800×525) ≈ 59.52 Hz
//
// All parameters overrideable for other resolutions.
// -----------------------------------------------------------------------------
module vga_timing #(
    parameter integer H_ACTIVE = 640,
    parameter integer H_FP     = 16,
    parameter integer H_SYNC   = 96,
    parameter integer H_BP     = 48,
    parameter integer V_ACTIVE = 480,
    parameter integer V_FP     = 10,
    parameter integer V_SYNC   = 2,
    parameter integer V_BP     = 33
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        pixel_stb,

    output reg         hsync,
    output reg         vsync,
    output reg         h_active,
    output reg         v_active,
    output wire [10:0] hcount,
    output wire [10:0] vcount
);
    localparam H_TOTAL     = H_ACTIVE + H_FP + H_SYNC + H_BP;   // 800
    localparam V_TOTAL     = V_ACTIVE + V_FP + V_SYNC + V_BP;   // 525
    localparam HSYNC_START = H_ACTIVE + H_FP;                    // 656
    localparam HSYNC_END   = HSYNC_START + H_SYNC;               // 752
    localparam VSYNC_START = V_ACTIVE + V_FP;                    // 490
    localparam VSYNC_END   = VSYNC_START + V_SYNC;               // 492

    reg [10:0] hcnt;
    reg [10:0] vcnt;

    assign hcount = hcnt;
    assign vcount = vcnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hcnt     <= 11'd0;
            vcnt     <= 11'd0;
            hsync    <= 1'b1;
            vsync    <= 1'b1;
            h_active <= 1'b0;
            v_active <= 1'b0;
        end else if (pixel_stb) begin
            if (hcnt == H_TOTAL - 1) begin
                hcnt <= 11'd0;
                if (vcnt == V_TOTAL - 1)
                    vcnt <= 11'd0;
                else
                    vcnt <= vcnt + 11'd1;
            end else begin
                hcnt <= hcnt + 11'd1;
            end

            hsync    <= ~((hcnt >= HSYNC_START) && (hcnt < HSYNC_END));
            vsync    <= ~((vcnt >= VSYNC_START) && (vcnt < VSYNC_END));
            h_active <= (hcnt < H_ACTIVE);
            v_active <= (vcnt < V_ACTIVE);
        end
    end
endmodule
