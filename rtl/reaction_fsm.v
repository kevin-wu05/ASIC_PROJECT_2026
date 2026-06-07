// -----------------------------------------------------------------------------
// 主控制状态机（游戏流程）
// 状态：
//   S_IDLE        : 空闲，等待 START
//   S_WAIT_RANDOM : 显示 ----，随机等待（500~5000ms）
//   S_PROMPT      : 显示 ||||，开始计时，等待 REACT
//   S_SHOW_RESULT : 显示本轮结果（数值或 FaiL）
//   S_SHOW_AVG    : 显示最近三次有效平均
//
// 规则：
// - 提示前按 REACT => Fail
// - REACT <100ms 或 >5000ms => Fail
// - Fail 不写入 history_avg3
// -----------------------------------------------------------------------------
module reaction_fsm (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start_pulse,
    input  wire       start_level,
    input  wire       react_pulse,
    input  wire       ms_tick,
    input  wire [12:0] random_wait_ms,
    input  wire [12:0] timer_value_ms,
    input  wire       timer_timeout_pulse,
    input  wire [12:0] avg_ms,
    input  wire [1:0] avg_count,

    output wire       timer_enable,
    output reg        timer_clr_pulse,
    output reg        hist_push_pulse,
    output reg  [12:0] hist_value_ms,

    output reg  [2:0] disp_mode,
    output reg  [12:0] disp_value_ms,

    output reg  [2:0] state,
    output reg        last_fail,
    output reg  [12:0] last_result_ms,
    output reg  [12:0] wait_target_ms,
    output reg  [12:0] wait_counter_ms
);
    // FSM state encoding
    localparam [2:0] S_IDLE        = 3'd0;
    localparam [2:0] S_WAIT_RANDOM = 3'd1;
    localparam [2:0] S_PROMPT      = 3'd2;
    localparam [2:0] S_SHOW_RESULT = 3'd3;
    localparam [2:0] S_SHOW_AVG    = 3'd4;

    localparam [2:0] DM_DASH  = 3'd0;
    localparam [2:0] DM_BAR   = 3'd1;
    localparam [2:0] DM_FAIL  = 3'd2;
    localparam [2:0] DM_VALUE = 3'd3;
    localparam [2:0] DM_AVG   = 3'd4;
    localparam [2:0] DM_IDLE  = 3'd5;   // 空闲态（和等待态区分）

    // 仅在提示态允许计时器累加
    assign timer_enable = (state == S_PROMPT);

    reg start_armed;  // 按下START后置1，松手后推进状态并清零

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state           <= S_IDLE;
            last_fail       <= 1'b0;
            last_result_ms  <= 13'd0;
            wait_target_ms  <= 13'd500;
            wait_counter_ms <= 13'd0;
            timer_clr_pulse <= 1'b0;
            hist_push_pulse <= 1'b0;
            hist_value_ms   <= 13'd0;
            start_armed     <= 1'b0;
        end else begin
            // 这些输出是“单拍脉冲”，每拍先清零，命中条件时再拉高
            timer_clr_pulse <= 1'b0;
            hist_push_pulse <= 1'b0;

            case (state)
                S_IDLE: begin
                    wait_counter_ms <= 13'd0;
                    if (start_pulse) begin
                        // 按下 START：仅武装，锁存随机等待目标，等松手再推进
                        start_armed    <= 1'b1;
                        wait_target_ms <= random_wait_ms;
                    end
                    if (start_armed && !start_level) begin
                        // 松手确认：推进至随机等待阶段
                        state           <= S_WAIT_RANDOM;
                        wait_counter_ms <= 13'd0;
                        start_armed     <= 1'b0;
                    end
                end

                S_WAIT_RANDOM: begin
                    start_armed <= 1'b0;  // 清除任何残余 armed 标志
                    if (react_pulse && ((wait_counter_ms + 13'd1) < wait_target_ms)) begin
                        // 仅在倒计时确实未到期时，提前按 REACT 才判 Fail
                        last_fail      <= 1'b1;
                        last_result_ms <= 13'd0;
                        state          <= S_SHOW_RESULT;
                    end else if (ms_tick) begin
                        if ((wait_counter_ms + 13'd1) >= wait_target_ms) begin
                            // 随机等待到时，进入提示态并清计时器
                            state           <= S_PROMPT;
                            wait_counter_ms <= 13'd0;
                            timer_clr_pulse <= 1'b1;
                        end else begin
                            wait_counter_ms <= wait_counter_ms + 13'd1;
                        end
                    end
                end

                S_PROMPT: begin
                    start_armed <= 1'b0;  // 清除任何残余 armed 标志
                    if (react_pulse) begin
                        // 用户响应，按范围判定成功/失败
                        if ((timer_value_ms < 13'd100) || (timer_value_ms > 13'd5000)) begin
                            last_fail <= 1'b1;
                        end else begin
                            last_fail       <= 1'b0;
                            // 仅成功值写入历史
                            hist_push_pulse <= 1'b1;
                            hist_value_ms   <= timer_value_ms;
                        end
                        last_result_ms <= timer_value_ms;
                        state          <= S_SHOW_RESULT;
                    end else if (timer_timeout_pulse) begin
                        // >5000ms 自动超时失败
                        last_fail      <= 1'b1;
                        last_result_ms <= 13'd5001;
                        state          <= S_SHOW_RESULT;
                    end
                end

                S_SHOW_RESULT: begin
                    if (start_pulse) begin
                        start_armed <= 1'b1;
                    end
                    if (start_armed && !start_level) begin
                        state       <= S_SHOW_AVG;
                        start_armed <= 1'b0;
                    end
                end

                S_SHOW_AVG: begin
                    if (start_pulse) begin
                        start_armed    <= 1'b1;
                        wait_target_ms <= random_wait_ms;
                    end
                    if (start_armed && !start_level) begin
                        state           <= S_WAIT_RANDOM;
                        wait_counter_ms <= 13'd0;
                        start_armed     <= 1'b0;
                    end
                end

                default: begin
                    state <= S_IDLE;
                end
            endcase
        end
    end

    always @(*) begin
        // 默认值，防止组合逻辑锁存
        disp_mode     = DM_DASH;
        disp_value_ms = 13'd0;

        case (state)
            S_IDLE: begin
                disp_mode = DM_IDLE;
            end

            S_WAIT_RANDOM: begin
                disp_mode = DM_DASH;
            end

            S_PROMPT: begin
                disp_mode = DM_BAR;
            end

            S_SHOW_RESULT: begin
                if (last_fail) begin
                    disp_mode = DM_FAIL;
                end else begin
                    disp_mode     = DM_VALUE;
                    disp_value_ms = last_result_ms;
                end
            end

            S_SHOW_AVG: begin
                disp_mode = DM_AVG;
                if (avg_count == 2'd0) begin
                    // 还没有有效成绩时显示 0000
                    disp_value_ms = 13'd0;
                end else begin
                    disp_value_ms = avg_ms;
                end
            end

            default: begin
                disp_mode = DM_DASH;
            end
        endcase
    end
endmodule
