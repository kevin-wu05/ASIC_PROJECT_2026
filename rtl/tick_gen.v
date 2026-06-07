// -----------------------------------------------------------------------------
// 时基发生器
// - ms_tick:   1ms 节拍（驱动游戏逻辑计时）
// - scan_tick: 数码管扫描节拍（驱动位选轮转）
// 参数默认基于 100MHz：
//   MS_DIV   = 100000  -> 1ms
//   SCAN_DIV = 25000   -> 0.25ms（4位轮转约1kHz刷新）
// -----------------------------------------------------------------------------
module tick_gen #(
    parameter integer MS_DIV   = 100000,
    parameter integer SCAN_DIV = 25000
) (
    input  wire clk,
    input  wire rst_n,
    output reg  ms_tick,
    output reg  scan_tick
);
    reg [31:0] ms_cnt;
    reg [31:0] scan_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ms_cnt    <= 32'd0;
            scan_cnt  <= 32'd0;
            ms_tick   <= 1'b0;
            scan_tick <= 1'b0;
        end else begin
            // tick 采用“单周期脉冲”形式，默认拉低
            ms_tick   <= 1'b0;
            scan_tick <= 1'b0;

            if (ms_cnt == MS_DIV - 1) begin
                ms_cnt  <= 32'd0;
                ms_tick <= 1'b1;
            end else begin
                ms_cnt <= ms_cnt + 32'd1;
            end

            if (scan_cnt == SCAN_DIV - 1) begin
                scan_cnt  <= 32'd0;
                scan_tick <= 1'b1;
            end else begin
                scan_cnt <= scan_cnt + 32'd1;
            end
        end
    end
endmodule
