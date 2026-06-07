// -----------------------------------------------------------------------------
// 4位数码管动态扫描驱动
// 输入 digit_codes 打包格式：{d3,d2,d1,d0}，每位 5bit 符号码
// Basys3 位选 an 与段选 seg 均为低有效
// -----------------------------------------------------------------------------
module seg_mux_driver (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       scan_tick,
    input  wire [19:0] digit_codes, // {d3,d2,d1,d0}, each 5-bit symbol
    output reg  [3:0] an,
    output wire [6:0] seg,
    output wire       dp
);
    reg [1:0] scan_sel;
    reg [4:0] cur_code;

    assign dp = 1'b1; // 小数点关闭（低有效，因此置1）

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_sel <= 2'd0;
        end else if (scan_tick) begin
            // 每个 scan_tick 切换到下一位
            scan_sel <= scan_sel + 2'd1;
        end
    end

    always @(*) begin
        case (scan_sel)
            2'd0: begin
                // d0：最右位
                an       = 4'b1110;
                cur_code = digit_codes[4:0];
            end
            2'd1: begin
                an       = 4'b1101;
                cur_code = digit_codes[9:5];
            end
            2'd2: begin
                an       = 4'b1011;
                cur_code = digit_codes[14:10];
            end
            default: begin
                // d3：最左位
                an       = 4'b0111;
                cur_code = digit_codes[19:15];
            end
        endcase
    end

    seg_decode u_seg_decode (
        .code(cur_code),
        .seg(seg)
    );
endmodule
