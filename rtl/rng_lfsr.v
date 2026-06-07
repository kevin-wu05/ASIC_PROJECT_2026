// -----------------------------------------------------------------------------
// 16-bit LFSR 伪随机序列发生器
// 多项式抽头：x^16 + x^14 + x^13 + x^11 + 1
// 说明：
// - 输出 rnd 每拍更新一次
// - 零态会锁死，故检测到 0 时强制跳回非零值
// -----------------------------------------------------------------------------
module rng_lfsr #(
    parameter [15:0] SEED = 16'hACE1
) (
    input  wire       clk,
    input  wire       rst_n,
    output wire [15:0] rnd
);
    reg [15:0] lfsr;
    wire feedback;

    // Fibonacci LFSR feedback
    assign feedback = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
    assign rnd = lfsr;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // SEED 为 0 时替换为默认非零种子，避免锁死
            lfsr <= (SEED == 16'h0000) ? 16'h1ACE : SEED;
        end else begin
            if (lfsr == 16'h0000) begin
                lfsr <= 16'h1ACE;
            end else begin
                lfsr <= {lfsr[14:0], feedback};
            end
        end
    end
endmodule
