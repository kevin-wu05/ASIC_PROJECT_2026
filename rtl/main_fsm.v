// -----------------------------------------------------------------------------
// 系统顶层核心（与板级 wrapper basys3_top 区分）
// 职责：
// 1) 产生时基（1ms/扫描节拍）
// 2) 按键去抖并转换为单脉冲
// 3) 产生随机等待时间
// 4) 调用 reaction_fsm 完成流程控制
// 5) 把显示模式转换为 4 位七段符号码并扫描输出
// -----------------------------------------------------------------------------
module main_fsm #(
    parameter integer MS_DIV          = 100000,
    parameter integer SCAN_DIV        = 25000,
    parameter integer DEBOUNCE_CYCLES = 1000000,
    parameter [15:0]  RNG_SEED        = 16'h1ACE
) (
    input  wire       clk_100m,
    input  wire       rst_n,
    input  wire       btn_start,
    input  wire       btn_react,
    output wire [6:0] seg,
    output wire       dp,
    output wire [3:0] an,
    // VGA / external display interface
    output wire [2:0]  vga_disp_mode,
    output wire [12:0] vga_disp_value_ms,
    output wire [12:0] vga_avg_ms,
    output wire [1:0]  vga_avg_count
);
    // 去抖计数器位宽（1_000_000 < 2^20）
    localparam integer DB_CNT_W = 20;

    // 自定义字符编码（传给 seg_decode）
    localparam [4:0] C_DASH = 5'd10;
    localparam [4:0] C_BAR  = 5'd11;
    localparam [4:0] C_F    = 5'd12;
    localparam [4:0] C_A    = 5'd13;
    localparam [4:0] C_I    = 5'd14;
    localparam [4:0] C_L    = 5'd15;

    localparam [2:0] DM_DASH  = 3'd0;
    localparam [2:0] DM_BAR   = 3'd1;
    localparam [2:0] DM_FAIL  = 3'd2;
    localparam [2:0] DM_VALUE = 3'd3;
    localparam [2:0] DM_AVG   = 3'd4;
    localparam [2:0] DM_IDLE  = 3'd5;

    // 时基
    wire ms_tick;
    wire scan_tick;

    // 去抖/脉冲
    wire start_level;
    wire react_level;
    wire start_pulse;
    wire react_pulse;

    // 伪随机等待值
    wire [15:0] rnd;
    wire [12:0] random_wait_ms;

    // 计时器接口
    wire timer_enable;
    wire timer_clr_pulse;
    wire [12:0] timer_value_ms;
    wire timer_timeout_pulse;

    // 历史均值接口
    wire hist_push_pulse;
    wire [12:0] hist_value_ms;
    wire [12:0] avg_ms;
    wire [1:0]  avg_count;

    // 显示接口（由 FSM 输出）
    wire [2:0] disp_mode;
    wire [12:0] disp_value_ms;

    // 调试导出信号（便于波形观察/ILA）
    wire [2:0] dbg_state;
    wire dbg_last_fail;
    wire [12:0] dbg_last_result_ms;
    wire [12:0] dbg_wait_target_ms;
    wire [12:0] dbg_wait_counter_ms;

    reg [4:0] d0;
    reg [4:0] d1;
    reg [4:0] d2;
    reg [4:0] d3;

    reg [3:0] thousands;
    reg [3:0] hundreds;
    reg [3:0] tens;
    reg [3:0] ones;
    reg [12:0] val_ms;

    // 打包给扫描驱动：{d3,d2,d1,d0}
    wire [19:0] digit_codes;

    tick_gen #(
        .MS_DIV(MS_DIV),
        .SCAN_DIV(SCAN_DIV)
    ) u_tick_gen (
        .clk(clk_100m),
        .rst_n(rst_n),
        .ms_tick(ms_tick),
        .scan_tick(scan_tick)
    );

    debounce_onepulse #(
        .CNT_MAX(DEBOUNCE_CYCLES),
        .CNT_W(DB_CNT_W)
    ) u_db_start (
        .clk(clk_100m),
        .rst_n(rst_n),
        .din(btn_start),
        // level 当前版本未使用，但保留方便后续扩展长按等逻辑
        .level(start_level),
        .pulse(start_pulse)
    );

    debounce_onepulse #(
        .CNT_MAX(DEBOUNCE_CYCLES),
        .CNT_W(DB_CNT_W)
    ) u_db_react (
        .clk(clk_100m),
        .rst_n(rst_n),
        .din(btn_react),
        .level(react_level),
        .pulse(react_pulse)
    );

    rng_lfsr #(
        .SEED(RNG_SEED)
    ) u_rng_lfsr (
        .clk(clk_100m),
        .rst_n(rst_n),
        .rnd(rnd)
    );

    // 把 16bit LFSR 映射到 [500, 5000] ms
    // 4501 个离散值：500 + (0..4500)
    assign random_wait_ms = 13'd500 + (rnd % 16'd4501);

    timer_ms u_timer_ms (
        .clk(clk_100m),
        .rst_n(rst_n),
        .clr(timer_clr_pulse),
        .en(timer_enable),
        .ms_tick(ms_tick),
        .value_ms(timer_value_ms),
        .timeout_pulse(timer_timeout_pulse)
    );

    history_avg3 u_history (
        .clk(clk_100m),
        .rst_n(rst_n),
        .push_valid(hist_push_pulse),
        .push_value_ms(hist_value_ms),
        .avg_ms(avg_ms),
        .valid_count(avg_count)
    );

    reaction_fsm u_fsm (
        .clk(clk_100m),
        .rst_n(rst_n),
        .start_pulse(start_pulse),
        .start_level(start_level),
        .react_pulse(react_pulse),
        .ms_tick(ms_tick),
        .random_wait_ms(random_wait_ms),
        .timer_value_ms(timer_value_ms),
        .timer_timeout_pulse(timer_timeout_pulse),
        .avg_ms(avg_ms),
        .avg_count(avg_count),
        .timer_enable(timer_enable),
        .timer_clr_pulse(timer_clr_pulse),
        .hist_push_pulse(hist_push_pulse),
        .hist_value_ms(hist_value_ms),
        .disp_mode(disp_mode),
        .disp_value_ms(disp_value_ms),
        .state(dbg_state),
        .last_fail(dbg_last_fail),
        .last_result_ms(dbg_last_result_ms),
        .wait_target_ms(dbg_wait_target_ms),
        .wait_counter_ms(dbg_wait_counter_ms)
    );

    always @(*) begin
        // 把毫秒值拆分为千百十个位
        val_ms    = disp_value_ms;
        thousands = val_ms / 13'd1000;
        hundreds  = (val_ms % 13'd1000) / 13'd100;
        tens      = (val_ms % 13'd100) / 13'd10;
        ones      = val_ms % 13'd10;

        // 默认给 0，避免组合逻辑锁存
        d3 = 5'd0;
        d2 = 5'd0;
        d1 = 5'd0;
        d0 = 5'd0;

        case (disp_mode)
            DM_IDLE,
            DM_DASH: begin
                // 空闲/等待态：----
                d3 = C_DASH;
                d2 = C_DASH;
                d1 = C_DASH;
                d0 = C_DASH;
            end
            DM_BAR: begin
                // 提示态：||||
                d3 = C_BAR;
                d2 = C_BAR;
                d1 = C_BAR;
                d0 = C_BAR;
            end
            DM_FAIL: begin
                // 失败态：FaiL
                d3 = C_F;
                d2 = C_A;
                d1 = C_I;
                d0 = C_L;
            end
            DM_VALUE,
            DM_AVG: begin
                // 数值显示：4位十进制（含前导0）
                d3 = {1'b0, thousands};
                d2 = {1'b0, hundreds};
                d1 = {1'b0, tens};
                d0 = {1'b0, ones};
            end
            default: begin
                // 异常保护：回退到 ----
                d3 = C_DASH;
                d2 = C_DASH;
                d1 = C_DASH;
                d0 = C_DASH;
            end
        endcase
    end

    assign vga_disp_mode     = disp_mode;
    assign vga_disp_value_ms = disp_value_ms;
    assign vga_avg_ms        = avg_ms;
    assign vga_avg_count     = avg_count;

    assign digit_codes = {d3, d2, d1, d0};

    seg_mux_driver u_seg_mux_driver (
        .clk(clk_100m),
        .rst_n(rst_n),
        .scan_tick(scan_tick),
        .digit_codes(digit_codes),
        .an(an),
        .seg(seg),
        .dp(dp)
    );

endmodule
