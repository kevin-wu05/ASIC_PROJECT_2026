# VGA 模块开发中的问题与解决

## 1. ModelSim 编译警告：TFMPC 端口不匹配

**现象**：给 `main_fsm` 新增 `vga_disp_mode` 等 4 个输出端口后，所有旧 testbench 编译产生警告：

```
Warning: (vopt-2685) [TFMPC] - Too few port connections for 'dut'. Expected 11, found 7.
Warning: (vopt-2718) [TFMPC] - Missing connection for port 'vga_avg_count'.
```

**原因**：旧 testbench（tb_main_fsm、tb_req01、tb_req03、tb_req04）使用 `.port_name(signal)` 命名连接方式例化 `main_fsm`，新增端口未被连接。

**解决**：已修复。在 `tb_main_fsm`、`tb_req01`、`tb_req03`、`tb_req04` 中为 `main_fsm` 例化补充了 `vga_disp_mode`、`vga_disp_value_ms`、`vga_avg_ms`、`vga_avg_count` 四个端口的 wire 声明和连接。所有 testbench 编译及仿真均实现 Errors: 0, Warnings: 0。

---

## 2. tb_vga 断言连续 4 轮修正

### 2.1 第一轮：4 个错误

**错误 1 — "hsync low during blanking after reset"**

测试在复位后立即检查 `!hsync`（期望 hsync=0），但实际 hsync=1。

**原因**：复位后 hcnt=0, vcnt=0，该位置处于可视区域（非同步脉冲区）。hsync 仅在 hcnt ∈ [656, 752) 时为低。

**修正**：将检查改为 `hsync == 1'b1`（复位后 hsync 应为高/未激活），并更新断言描述。

**错误 2 — "vsync low during blanking after reset"**

同上，复位后 vsync=1，不在垂直同步脉冲区（vcnt ∈ [490, 492)）。

**修正**：将检查改为 `vsync == 1'b1`。

**错误 3 — "vcount wraps to 0 after 524"**

测试在 vcount==524 后 wait_pix(800)，期望 vcount==1，实际 vcount==0。

**原因**：vcount==524 是最后一行的索引（V_TOTAL=525，行索引 0~524）。在行 524 内等待 800 像素（≈一行），必然跨过水平回扫边界，此时 hcnt 从 799 归零触发 vcnt 从 524 归零。vcnt 正确值是 0 而非 1。

**修正**：将期望值从 `11'd1` 改为 `11'd0`。

**错误 4 — "FAIL mode: dark red background"**

测试在切换 disp_mode 到 DM_FAIL 后采样 RGB，未得到预期的暗红背景 12'h800。

**原因**：采样位置不在主显示区域内。DM_FAIL 的暗红背景仅作用于 `in_main` 区域（vcount∈[200,216), hcount∈[240,400)），测试在未知的位置采样，大概率落在默认背景区域（深蓝 12'h002）。

**修正**：在下一次迭代中加入导航逻辑，确保采样在主显示区域内进行。

### 2.2 第二轮：2 个错误

**错误 1 — "BAR mode: dark green bg in main area"**

期望 12'h080，实际得到其他颜色。

**原因**：导航用了 `while (vcount < 204 || vcount > 215)`，得到 vcount≈204~215，hcount≈240~260。在 hcount=246~249 区间，`|` 字模（0x18 = 0b00011000）的 font_col=3~4 对应亮像素，输出前景色 {0,F,0} 而非背景色 {0,8,0}。

**错误 2 — "AVG mode: dark blue bg in main area"**

同理，在 AVG 模式采样位置可能命中字符 `A`、`V`、`G` 的亮像素。

**修正**：需要精确导航到 font_col=0（每个字符最左侧像素列），因为该字模中所有字符的 bit7 均为 0（左边距设计），该位置始终为背景色。

### 2.3 第三轮：6 个错误，发现根因

**调试输出关键信息**：

```
(h=241 v=198 act=11 rgb=002)
```

**三个问题同时存在**：

| 问题 | 期望 | 实际 | 原因 |
|------|------|------|------|
| vcount | 200 | 198 | `while (vcount < 198 \|\| vcount > 202)` 在 vcount=198 时退出，比主区域起点 200 少 2 像素 |
| hcount | 240 | 241 | `while (hcount !== 240) wait_pix(1)` 在 hcount=240 退出后，紧接着 `@(posedge clk)` 又触发了一次 pixel_stb，把 hcount 推到 241 |
| 区域 | main area | default | vcount=198 不满足 in_main 条件（需要 ≥200），回退到默认背景 12'h002 |

**第三个问题（font_col 漂移）**：每次模式切换后用 `wait_pix(1)` 只推进 1 像素，连续 5 次切换后 font_col 从 0 漂移到 5，此时某些字符的 bit2 可能是 1（亮像素），导致背景色检查失败。

### 2.4 第四轮：最终修正（全部通过）

采用三个策略组合：

**策略 1 — 精确定位 vcount**：将 `while (vcount < 198 || vcount > 202)` 改为 `while (vcount !== 200)`，确保 vcount 恰好为 200。

**策略 2 — 去除延迟采样**：删除 while 循环后的 `@(posedge clk)`。while 循环在 `wait_pix(1)` 的 `@(posedge clk iff pixel_stb)` 内部已将 hcount 推进到目标值，无需额外时钟边沿。用 `#1`（1ps 延迟）替代，让组合逻辑在 delta 周期内稳定。

**策略 3 — 每次模式切换后重新导航**：每次检查前都执行 `while (hcount !== TARGET)` 重新定位到 font_col=0 的位置，确保始终在背景色采样点：

```verilog
// 每个模式的检查模式
disp_mode = NEW_MODE;
wait_pix(1);                        // 让模式切换生效（推进 1 像素）
while (hcount !== TARGET_H) wait_pix(1);  // 重定位到暗像素位置
#1;
j = {vga_r, vga_g, vga_b};         // 采样
check(j == EXPECTED_COLOR, ...);
```

---

## 3. 架构与技术决策

### 3.1 像素时钟方案：/4 分频 vs PLL

| 方案 | 像素时钟 | 帧率 | 兼容性 |
|------|----------|------|--------|
| `/4` 分频（本设计） | 25.000 MHz | 59.52 Hz | 仿真正常，上板时多数显示器可接受 |
| Vivado PLL | 25.175 MHz | 60.00 Hz | 严格符合 VESA 标准，推荐上板时使用 |

**决策**：仿真和 RTL 框架使用 `/4` 分频（简单可靠），用户上板时可通过 Vivado Clocking Wizard 替换为 PLL。

### 3.2 帧缓冲 vs 实时生成

1920×1080@30Hz 一帧需 259KB~3MB 显存，Basys3 仅有 225KB BRAM。选择 640×480 实时像素生成（无需帧缓冲），字模 ROM 仅占约 3Kbit。

### 3.3 字模设计：font_col=0 全暗约定

设计字模时有意在所有字符左侧留 1 像素空白（所有 glyph 的 bit7=0），确保 `hcount % 8 == 0` 位置始终为背景色。这为测试中的"暗像素采样"提供了可靠锚点，无需依赖特定字符的内容。

### 3.4 `!==` vs `!=`

`!==`（case inequality）在操作数全为 0/1 定值信号时与 `!=` 行为一致。本设计中 `while (hcount !== 11'd240)` 中使用 `!==` 不会导致额外问题，但严格来说 `!=` 更符合数值比较语义惯例。

---

## 4. 测试策略教训

| 教训 | 说明 |
|------|------|
| 不要假设复位后同步信号状态 | 复位后计数器=0，需根据时序参数判断同步极性，不能想当然 |
| 像素精确定位需要处理回绕 | hcount/vcount 循环计数，`while (cnt < target)` 在 target 已过去时会死等一整帧 |
| `@(posedge clk)` 后计数器可能已变化 | 每次时钟边沿都可能触发 pixel_stb，必须检查后续边沿是否需要 |
| 模式切换后采样位置不可靠 | 必须每次重新导航到已知位置，不能假设"前一个位置还是背景" |
| vcount 导航不能只用 `<` 或 `>` | 需要用 `!==` 或 `!=` 配合回绕处理，否则在计数器已越过目标时会长时间空转 |

---

## 5. 测试覆盖总结

最终 tb_vga 覆盖 12 个测试点，加上 7 个原有 testbench，**共计 101 个断言全部通过**：

- 时序正确性：hsync 脉冲位置/宽度、计数器范围、帧回绕
- 同步极性：active-low hsync/vsync 验证
- 有效区标志：h_active/v_active 正确性
- 消隐期输出：RGB=0
- 多模式背景色：DASH/BAR/FAIL/VALUE/AVG 各模式背景色独立验证
- 模式切换响应：RGB 值随 disp_mode 变化
- 字模亮像素：BAR 模式 `|` 字符前景色正确
