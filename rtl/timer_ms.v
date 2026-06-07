// -----------------------------------------------------------------------------
// 反应计时器（毫秒）
// - en && ms_tick 时累加
// - clr 高优先级清零
// - value_ms 最大记到 5001（用于区分 >5000ms 超时）
// - 当 value_ms 从 5000 再前进时产生 timeout_pulse（1拍）
// -----------------------------------------------------------------------------
module timer_ms (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       clr,
    input  wire       en,
    input  wire       ms_tick,
    output reg [12:0] value_ms,
    output reg        timeout_pulse
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            value_ms      <= 13'd0;
            timeout_pulse <= 1'b0;
        end else begin
            // 默认无超时脉冲
            timeout_pulse <= 1'b0;

            if (clr) begin
                // 异步流程进入新一轮时，由 FSM 发 clr 脉冲清零
                value_ms <= 13'd0;
            end else if (en && ms_tick) begin
                if (value_ms < 13'd5001) begin
                    value_ms <= value_ms + 13'd1;
                end
                if (value_ms == 13'd5000) begin
                    timeout_pulse <= 1'b1; // timeout when elapsed > 5000ms
                end
            end
        end
    end
endmodule
