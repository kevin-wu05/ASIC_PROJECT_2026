// -----------------------------------------------------------------------------
// 最近三次“有效成绩”历史与平均值
// - 仅在 push_valid=1 时写入（Fail 不应触发写入）
// - v0: 最新, v1: 次新, v2: 第三新
// - valid_count: 0~3，表示当前有效样本数
// -----------------------------------------------------------------------------
module history_avg3 (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       push_valid,
    input  wire [12:0] push_value_ms,
    output reg  [12:0] avg_ms,
    output reg  [1:0]  valid_count
);
    // 历史样本（仅保存有效成绩）
    reg [12:0] v0;
    reg [12:0] v1;
    reg [12:0] v2;

    // 最大和：3*5000=15000，15bit 足够
    reg [14:0] sum;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v0         <= 13'd0;
            v1         <= 13'd0;
            v2         <= 13'd0;
            valid_count <= 2'd0;
        end else if (push_valid) begin
            case (valid_count)
                2'd0: begin
                    // 第1个有效样本
                    v0          <= push_value_ms;
                    valid_count <= 2'd1;
                end
                2'd1: begin
                    // 第2个有效样本
                    v1          <= v0;
                    v0          <= push_value_ms;
                    valid_count <= 2'd2;
                end
                default: begin
                    // 已满3个后滑动窗口更新
                    v2          <= v1;
                    v1          <= v0;
                    v0          <= push_value_ms;
                    valid_count <= 2'd3;
                end
            endcase
        end
    end

    always @(*) begin
        sum = 15'd0;
        case (valid_count)
            2'd0: begin
                // 无有效样本，默认显示 0
                sum    = 15'd0;
                avg_ms = 13'd0;
            end
            2'd1: begin
                sum    = {2'd0, v0};
                avg_ms = sum[12:0];
            end
            2'd2: begin
                sum    = {2'd0, v0} + {2'd0, v1};
                avg_ms = sum / 15'd2;
            end
            default: begin
                sum    = {2'd0, v0} + {2'd0, v1} + {2'd0, v2};
                avg_ms = sum / 15'd3;
            end
        endcase
    end
endmodule
