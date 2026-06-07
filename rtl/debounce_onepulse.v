// -----------------------------------------------------------------------------
// 按键去抖 + 单脉冲
// 1) 两级同步器把异步机械按键信号同步到 clk 域
// 2) 若采样值与 stable_state 连续保持 CNT_MAX 个周期，才更新稳定态
// 3) 仅在“稳定上升沿”时输出 pulse=1（持续 1 个 clk）
// -----------------------------------------------------------------------------
module debounce_onepulse #(
    parameter integer CNT_MAX = 1000000,
    parameter integer CNT_W   = 20
) (
    input  wire clk,
    input  wire rst_n,
    input  wire din,
    output wire level,
    output reg  pulse
);
    // 异步输入同步寄存器
    reg sync_ff0;
    reg sync_ff1;
    // 去抖后的稳定电平
    reg stable_state;
    // 连续不一致计数器
    reg [CNT_W-1:0] cnt;

    assign level = stable_state;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_ff0      <= 1'b0;
            sync_ff1      <= 1'b0;
            stable_state  <= 1'b0;
            cnt           <= {CNT_W{1'b0}};
            pulse         <= 1'b0;
        end else begin
            // 两级同步，降低亚稳风险
            sync_ff0 <= din;
            sync_ff1 <= sync_ff0;
            // 默认 pulse 拉低，仅在稳定上升沿瞬时拉高
            pulse    <= 1'b0;

            if (sync_ff1 == stable_state) begin
                // 输入与稳定态一致：计数器清零
                cnt <= {CNT_W{1'b0}};
            end else begin
                if (cnt == CNT_MAX - 1) begin
                    // 连续不一致达到阈值，确认状态翻转
                    cnt          <= {CNT_W{1'b0}};
                    stable_state <= sync_ff1;
                    if (sync_ff1) begin
                        pulse <= 1'b1; // one pulse on stable rising edge
                    end
                end else begin
                    cnt <= cnt + {{(CNT_W-1){1'b0}}, 1'b1};
                end
            end
        end
    end
endmodule
