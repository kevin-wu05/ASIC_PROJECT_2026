# 人体反应测试仪设计报告

2026年专用集成电路设计方法 Project

姓名：吴雨伦  
学号：23307140081

| 项目 | 内容 |
|---|---|
| 项目名称 | 人体反应测试仪 |
| 目标平台 | Digilent Basys 3, Xilinx Artix-7 XC7A35T-1CPG236 |
| 设计语言 | Verilog HDL |
| 综合实现工具 | Vivado 2025.2.1 |
| 仿真工具 | ModelSim SE-64 2020.4 |
| 顶层模块 | `basys3_top` |

## 一、设计规划

### 1.1 设计要求

本项目的目标是设计一个人体反应测试仪。系统需要使用两个按键完成交互：**START** 键用于开始测试和切换显示模式，**REACT** 键用于在提示出现后记录被测试者的反应。显示方式可采用四位八段 LED，也允许使用 LCD、HDMI、VGA 等替代显示接口。本设计同时使用四位七段数码管、VGA 显示和板载 LED，七段数码管满足基本数值/符号显示，VGA 和 LED 用于增强可读性。

一次测试的功能要求如下。按下 START 后，系统显示等待提示，经过一个随机等待时间后显示反应提示。随机等待时间必须位于 500 ms 到 5 s 范围内。提示出现后，系统记录从提示出现到 REACT 键按下之间的时间，时间分辨率为 1 ms，最大有效测量时间为 5000 ms。若在提示出现前按 REACT、反应时间小于 100 ms，或反应时间大于 5000 ms，系统必须判定为失败并显示 `FaiL`。每次测试结束后，系统先显示本次结果；再次按 START 显示最近三次有效测量的平均值；再按 START 开始下一轮测试。

项目还要求在报告中体现自顶向下设计流程、系统框图、RTL 设计、功能仿真、综合、物理实现、时序分析、FPGA 下载调试与游戏过程测试。如果使用 AI 工具辅助，必须单独说明 AI 工具的使用范围、人工修改内容以及对生成内容的理解和核对。

#### 要求实现情况

下表汇总项目要求、RTL 实现方式和验证方式。

| 要求 | 实现方式 | 验证方式 | 状态 |
|---|---|---|---|
| 两个按键：START 和 REACT | 顶层把 BTNC 映射为 START、BTNU 映射为 REACT、BTND 映射为高有效板级复位；内部复位统一使用低有效 `rst_n`。 | 顶层 Testbench 直接驱动 BTNC/BTNU/BTND，检查复位、进入等待、进入提示、正常反应、结果到平均再到下一轮。 | 已满足 |
| 按键消抖 | `debounce_onepulse` 先做两级同步，再要求输入稳定达到阈值后更新 `level`，仅稳定上升沿输出一个时钟周期的 `pulse`。 | 消抖 Testbench 覆盖短毛刺、阈值前后、长按不重复触发、释放不产生上升脉冲、重复按键和复位。 | 已满足 |
| START 后等待显示 | START 按下时锁存随机等待值，START 释放后进入等待态；七段显示为 `----`，VGA 显示为 `WAIT...`。 | 集成 Testbench 检查进入 `S_WAIT_RANDOM` 后显示模式为 `DM_DASH`，并采样七段管四位均为横线。 | 已满足 |
| 随机等待 500 ms 到 5 s | 16 位 LFSR 每拍更新，主控用 500 加上随机数对 4501 取模的方式映射到 500 到 5000 ms。 | RNG Testbench 检查非零序列、零种子保护和映射端点；集成 Testbench 检查锁存等待目标始终在要求范围内。 | 已满足 |
| 提示后开始计时 | 随机等待到期后状态机进入提示态，同时给计时器清零脉冲；计时器只在提示态使能。 | 状态机 Testbench 检查等待到期、提示态、清零脉冲和 `timer_enable`；集成 Testbench 检查提示态导出 `DM_BAR`。 | 已满足 |
| 1 ms 分辨率 | `tick_gen` 在 100 MHz 时钟下默认每 100000 个周期产生一个单周期 `ms_tick`，计时器只在 `en` 和 `ms_tick` 同时为 1 时加 1。 | 时基 Testbench 检查 tick 周期和单周期宽度；计时器 Testbench 检查使能门控、清零优先级和逐毫秒递增。 | 已满足 |
| 有效时间 100 ms 到 5000 ms | 状态机把 100 ms 和 5000 ms 判为有效；小于 100 ms 或大于 5000 ms 判为失败；计时器在 5001 ms 产生超时脉冲并饱和。 | 反应状态机和主控集成 Testbench 直接检查 0、99、100、5000、5001 ms 以及 timeout 脉冲。 | 已满足 |
| 提前反应失败 | 在随机等待态中，如果 REACT 在等待目标到达前出现，状态机立即进入失败结果页，不写入历史。 | 状态机 Testbench 覆盖早按和到期边界；主控集成 Testbench 检查早按后 `last_fail=1` 且平均样本数不增加。 | 已满足 |
| 失败显示 `FaiL` | 失败状态下显示模式为 `DM_FAIL`；七段符号码依次映射为 F、a、i、L；VGA 显示 `FAIL`。 | 七段显示 Testbench 检查 F/a/i/L 段码，集成 Testbench 检查失败结果页显示，VGA Testbench 检查 `FAIL` 字符和红色配色。 | 已满足 |
| 本次结果显示 | 有效反应时保存本次毫秒值，并将该值输出给七段和 VGA；失败时输出 `FaiL`。 | 状态机 Testbench 检查 100 ms、5000 ms 有效边界显示为数值；集成 Testbench 检查显示值与 FSM 记录值一致。 | 已满足 |
| 最近三次有效平均 | `history_avg3` 只接收有效结果写入脉冲，保存最新三个样本，样本不足三次时按已有样本求平均。 | 历史平均 Testbench 覆盖 0/1/2/3 样本、整数截断、第四/第五个样本滑动窗口和复位清除；集成 Testbench 检查失败不更新历史。 | 已满足 |
| START 切换结果/平均/下一轮 | START 使用“按下武装、释放推进”，结果页释放 START 进入平均页，平均页释放 START 开始下一轮。 | START 专项 Testbench 覆盖长按、短按、抖动、WAIT/PROMPT 中 START 忽略和复位清 armed；顶层 Testbench 覆盖完整交互流程。 | 已满足 |
| VGA 显示增强 | `vga_timing` 产生 640x480@约 60 Hz 时序，`vga_display` 根据状态输出等待、提示、失败、结果和平均文字。 | VGA 时序 Testbench 检查 800x525 扫描、同步区、可见区和回绕；VGA 显示 Testbench 检查文字、居中、颜色、blanking 黑色和数字拆分。 | 已满足 |
| FPGA 实现与时序闭合 | Vivado 以 `basys3_top` 为顶层，使用 100 MHz 时钟约束、Basys 3 引脚约束和 VGA 输出多周期约束。 | 非仿真全流程已完成，综合与 bitstream 均完成；实现后 WNS 为 0.596 ns，TNS 为 0，DRC 和路由结果无错误。 | 已满足 |
| 实物下载和演示记录 | 生成 bitstream 并上板。 | 手动板级验证、测试。 | 已满足 |

### 1.2 设计思路

本设计采用自顶向下的方法。首先确定板级输入输出：100 MHz 系统时钟、START 键、REACT 键、复位键、四位七段数码管、16 个 LED 和 VGA 接口。随后将需求拆分为可以独立验证的模块：时基生成、按键同步消抖、随机等待、毫秒计时、反应测试状态机、历史平均、七段显示扫描和 VGA 显示。

系统核心是反应测试状态机。它只处理消抖后的按键脉冲、毫秒 tick、随机等待值、计时器值和历史平均值，不直接接触板级引脚。这种划分让游戏规则和外设驱动分离，边界条件也更容易验证。按键模块保证机械按键不会因抖动造成多次触发；LFSR 提供随机等待输入；计时器以 1 ms tick 递增；历史平均模块只记录有效结果，失败测试不会污染最近三次平均值。

显示采用两条路径。七段数码管负责显示项目要求中的核心符号和数值，包括 `----`、`||||`、`FaiL`、本次毫秒数和平均毫秒数。VGA 显示提供更直观的文字与颜色状态，例如等待、提示、失败、结果和平均值。LED 在提示态全亮，作为额外视觉提示。

```mermaid
flowchart TB
    IDLE["空闲状态<br/>VGA 启动提示"] -->|START 释放| WAIT["随机等待<br/>500-5000 ms"]
    WAIT -->|等待到期| PROMPT["提示出现<br/>计时器清零并使能"]
    PROMPT -->|REACT 有效| RESULT["结果显示<br/>数值或 FaiL"]
    RESULT -->|START 释放| AVG["平均显示<br/>最近三次有效成绩"]
    AVG -->|START 释放，下一轮| WAIT
    WAIT -->|提前 REACT| FAIL["失败路径<br/>提前、过快或超时"]
    PROMPT -->|<100 ms 或 >5000 ms| FAIL
    FAIL -->|显示失败| RESULT
```

### 1.3 设计环境与流程

#### 1.3.1 设计平台

开发板为 Digilent Basys 3，FPGA 器件为 Xilinx Artix-7 `xc7a35tcpg236-1`。开发板提供项目所需的 100 MHz 时钟、按键、LED、四位七段数码管和 VGA 接口。

本项目采用源码目录与 Vivado 工程目录分离的组织方式。Vivado 工程引用源码目录下的 RTL、约束和脚本文件。

#### 1.3.2 开发板和 EDA 工具使用说明

板级按键映射为：BTNC 对应 START，BTNU 对应 REACT，BTND 对应复位。BTND 在开发板上为高有效，顶层模块中取反得到内部低有效复位。数码管的段选和位选均为低有效，VGA 使用 12 位 RGB 与水平/垂直同步信号，LED 为高有效。

功能仿真使用 ModelSim SE-64 2020.4。综合、实现和 bitstream 生成使用 Vivado 2025.2.1。全流程已经完成，并生成了综合、实现、时序、功耗和 bitstream 等报告。

#### 1.3.3 设计流程图

```mermaid
flowchart TD
    A["阅读项目要求文档<br/>了解项目的详细要求"] --> B["确定板级接口和模块划分"]
    B --> C["编写 RTL<br/>状态机、计时、随机、显示"]
    C --> D["ModelSim 功能仿真和边界验证"]
    D --> E["Vivado 综合<br/>检查资源和综合时序"]
    E --> F["Vivado 实现<br/>检查 DRC、路由、静态时序"]
    F --> G["生成 bitstream<br/>上板测试"]
```

## 二、设计实现

### 2.1 框图介绍

顶层模块 `basys3_top` 连接板级引脚，并把按键、显示和 VGA 信号交给内部模块。主控模块 `main_fsm` 集成 tick、消抖、随机数、计时器、反应状态机、历史平均和七段显示。VGA 子系统由 `vga_timing` 和 `vga_display` 组成，前者产生 640x480@60 Hz 的扫描时序，后者根据游戏状态输出文字和颜色。

```mermaid
flowchart LR
    CLK["100 MHz Clock"] --> TOP["basys3_top<br/>板级顶层"]
    BTN["BTNC/BTNU/BTND"] --> TOP

    subgraph MAINBOX_DETAIL["主控内部模块"]
        TICK["tick_gen<br/>1 ms/扫描 tick"] --> FSM["reaction_fsm<br/>游戏规则和显示模式"]
        DB["debounce_onepulse<br/>START/REACT 消抖"] --> FSM
        RNG["rng_lfsr<br/>随机等待值"] --> FSM
        TIMER["timer_ms<br/>毫秒计时"] <--> FSM
        HIST["history_avg3<br/>有效成绩平均"] <--> FSM
    end

    TOP -->|时钟/复位/按键| TICK
    TOP --> DB
    TOP --> RNG
    TOP --> TIMER
    TOP --> HIST
    FSM --> DISP["显示模式/数值"]
    DISP --> SEG["七段译码<br/>动态扫描"]
    DISP --> VD["vga_display<br/>文字和颜色"]
    DISP --> LED["LED 提示"]
    TOP --> VT["vga_timing<br/>640x480 时序"]
    VT --> VGA["VGA RGB/HS/VS"]
    VD --> VGA
    SEG --> SEGOUT["seg/an/dp"]
```

### 2.2 模块设计和验证

本节按照模块边界说明 RTL 设计，并给出对应 testbench 覆盖点。由于 testbench 正确性需要谨慎判断，报告中不把“测试通过”直接等同于形式化证明，而是明确说明每个 testbench 检查了哪些边界、哪些地方属于白盒观测。

#### 2.2.0 接口表说明

接口表统一采用“信号名、方向、位宽、时钟域/有效条件、含义”的格式。`rst_n` 均表示低有效复位；除板级异步按键和 VGA 物理输出外，内部逻辑均工作在 100 MHz 系统时钟域或由该时钟产生的 clock enable 域。

#### 2.2.1 反应测试状态机

`reaction_fsm` 是游戏规则的核心。状态编码、显示模式编码和提示态计时器使能直接决定系统能显示 `----`、`||||`、`FaiL`（这里严格按照项目要求文档里的“FaiL”来实现）、本次结果和平均值。START 采用“按下武装、释放推进”的方式，避免 START 长按时立即跨过多个状态；相关状态编码和转移逻辑如下。

**`reaction_fsm` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `clk` | input | 1 | 100 MHz | 状态机时钟 |
| `rst_n` | input | 1 | 低有效 | 状态机复位 |
| `start_pulse` | input | 1 | 单周期脉冲 | START 稳定上升沿 |
| `start_level` | input | 1 | 消抖后电平 | START 当前稳定电平，用于释放推进 |
| `react_pulse` | input | 1 | 单周期脉冲 | REACT 稳定上升沿 |
| `ms_tick` | input | 1 | 单周期 clock enable | 1 ms 等待计数节拍 |
| `random_wait_ms` | input | 13 | START 时锁存 | 随机等待目标，500 到 5000 ms |
| `timer_value_ms` | input | 13 | 提示态计时 | 当前反应时间 |
| `timer_timeout_pulse` | input | 1 | 单周期脉冲 | 计时器超过 5000 ms |
| `avg_ms` | input | 13 | 组合/寄存值 | 最近有效成绩平均值 |
| `avg_count` | input | 2 | 组合/寄存值 | 有效历史样本数 |
| `timer_enable` | output | 1 | 提示态为 1 | 使能毫秒计时器 |
| `timer_clr_pulse` | output | 1 | 单周期脉冲 | 进入提示态时清零计时器 |
| `hist_push_pulse` | output | 1 | 单周期脉冲 | 有效反应结果写入历史 |
| `hist_value_ms` | output | 13 | 与 `hist_push_pulse` 同拍有效 | 写入历史的反应时间 |
| `disp_mode` | output | 3 | 状态派生 | 七段/VGA 显示模式 |
| `disp_value_ms` | output | 13 | 状态派生 | 当前显示的毫秒值 |
| `state` | output | 3 | 调试/验证 | 当前 FSM 状态 |
| `last_fail` | output | 1 | 结果页有效 | 最近一次测试是否失败 |
| `last_result_ms` | output | 13 | 结果页有效 | 最近一次测试记录值 |
| `wait_target_ms` | output | 13 | 等待态有效 | 本轮随机等待目标 |
| `wait_counter_ms` | output | 13 | 等待态有效 | 随机等待已计数时间 |

等待状态中，如果 REACT 在随机等待目标尚未到期前出现，则判定为提前反应失败；如果等待计数到期，则进入提示状态并发出计时器清零脉冲。提示状态中，反应时间小于 100 ms 或大于 5000 ms 均失败，100 ms 和 5000 ms 是有效边界；超时脉冲对应大于 5000 ms。状态转移和边界判定片段直接体现这些规则。

状态编码和显示模式编码的核心代码如下（`rtl/reaction_fsm.v`）：

```verilog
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
localparam [2:0] DM_IDLE  = 3'd5;

assign timer_enable = (state == S_PROMPT);
```

随机等待、提前反应和提示进入的核心状态转移如下（`rtl/reaction_fsm.v`）：

```verilog
S_IDLE: begin
    wait_counter_ms <= 13'd0;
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

S_WAIT_RANDOM: begin
    start_armed <= 1'b0;
    if (react_pulse && ((wait_counter_ms + 13'd1) < wait_target_ms)) begin
        last_fail      <= 1'b1;
        last_result_ms <= 13'd0;
        state          <= S_SHOW_RESULT;
    end else if (ms_tick) begin
        if ((wait_counter_ms + 13'd1) >= wait_target_ms) begin
            state           <= S_PROMPT;
            wait_counter_ms <= 13'd0;
            timer_clr_pulse <= 1'b1;
        end else begin
            wait_counter_ms <= wait_counter_ms + 13'd1;
        end
    end
end
```

反应时间有效范围和失败判定的核心代码如下（`rtl/reaction_fsm.v`）：

```verilog
S_PROMPT: begin
    start_armed <= 1'b0;
    if (react_pulse) begin
        if ((timer_value_ms < 13'd100) || (timer_value_ms > 13'd5000)) begin
            last_fail <= 1'b1;
        end else begin
            last_fail       <= 1'b0;
            hist_push_pulse <= 1'b1;
            hist_value_ms   <= timer_value_ms;
        end
        last_result_ms <= timer_value_ms;
        state          <= S_SHOW_RESULT;
    end else if (timer_timeout_pulse) begin
        last_fail      <= 1'b1;
        last_result_ms <= 13'd5001;
        state          <= S_SHOW_RESULT;
    end
end
```

```mermaid
stateDiagram-v2
    [*] --> S_IDLE
    S_IDLE --> S_WAIT_RANDOM: START 按下锁存随机值，释放后推进
    S_WAIT_RANDOM --> S_PROMPT: wait_counter + 1 >= wait_target
    S_WAIT_RANDOM --> S_SHOW_RESULT: 提示前 REACT，Fail
    S_PROMPT --> S_SHOW_RESULT: REACT 或 timeout
    S_SHOW_RESULT --> S_SHOW_AVG: START 释放
    S_SHOW_AVG --> S_WAIT_RANDOM: START 释放
```

START 武装/释放机制：

```mermaid
flowchart TD
    A["START 稳定按下"] --> B["置 start_armed<br/>锁存 random_wait_ms"]
    B --> C{"START 已释放?"}
    C -->|是| D["进入 WAIT_RANDOM"]
    C -->|否| E["保持当前状态<br/>不重复推进"]
    E --> C
```

#### 2.2.2 时基与计时模块

`tick_gen` 接收 100 MHz 时钟，默认 `MS_DIV=100000`，因此每 100000 个时钟周期产生一次 `ms_tick`，对应 1 ms；默认 `SCAN_DIV=25000`，用于数码管扫描节拍。分频计数和单周期脉冲产生方式如下。testbench 使用较小分频参数加速仿真，并检查 tick 不提前、只持续一个周期、复位后重新计数。

**`tick_gen` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `MS_DIV` | parameter | integer | 默认 100000 | 100 MHz 下 1 ms 分频系数 |
| `SCAN_DIV` | parameter | integer | 默认 25000 | 七段扫描 clock enable 分频系数 |
| `clk` | input | 1 | 100 MHz | 分频计数时钟 |
| `rst_n` | input | 1 | 低有效 | 分频器复位 |
| `ms_tick` | output | 1 | 单周期脉冲 | 1 ms 计时节拍 |
| `scan_tick` | output | 1 | 单周期脉冲 | 七段动态扫描节拍 |

`timer_ms` 在 `en && ms_tick` 时递增，`clr` 优先级高于计数使能。计数到 5000 ms 仍属于有效边界；下一次 tick 使计数到 5001 并产生一个周期的 `timeout_pulse`，随后保持在 5001，避免重复超时。有效上限、超时脉冲和饱和行为如下。验证覆盖清零优先级、禁用保持、5000/5001 边界、超时脉冲宽度和饱和行为。

**`timer_ms` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `clk` | input | 1 | 100 MHz | 计时器时钟 |
| `rst_n` | input | 1 | 低有效 | 计时器复位 |
| `clr` | input | 1 | 高优先级 | 清零当前计时值 |
| `en` | input | 1 | 与 `ms_tick` 同用 | 提示态计时使能 |
| `ms_tick` | input | 1 | 单周期 clock enable | 毫秒递增节拍 |
| `value_ms` | output | 13 | 0 到 5001 | 当前计时值，5001 表示超时边界 |
| `timeout_pulse` | output | 1 | 单周期脉冲 | 从 5000 继续递增时产生 |

1 ms tick 和扫描 tick 的分频核心代码如下（`rtl/tick_gen.v`）：

```verilog
module tick_gen #(
    parameter integer MS_DIV   = 100000,
    parameter integer SCAN_DIV = 25000
) (
    input  wire clk,
    input  wire rst_n,
    output reg  ms_tick,
    output reg  scan_tick
);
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
endmodule
```

计时器的有效上限和超时饱和核心代码如下（`rtl/timer_ms.v`）：

```verilog
if (clr) begin
    value_ms <= 13'd0;
end else if (en && ms_tick) begin
    if (value_ms < 13'd5001) begin
        value_ms <= value_ms + 13'd1;
    end
    if (value_ms == 13'd5000) begin
        timeout_pulse <= 1'b1;
    end
end
```

#### 2.2.3 按键处理模块

`debounce_onepulse` 由两级同步器、稳定计数器和单脉冲输出组成。输入与稳定状态连续不同达到 `CNT_MAX` 周期后才更新 `level`，仅稳定上升沿产生一个周期的 `pulse`。同步、稳定计数和单脉冲产生过程如下。验证覆盖短高电平毛刺、稳定阈值前后、长按不重复触发、释放不产生上升脉冲、重复按键和复位清除。

从实现原理看，这个模块采用的是“先同步、再确认、最后脉冲化”的处理方式。机械按键相对于 100 MHz 系统时钟属于异步输入，如果直接送入状态机或计数逻辑，一方面可能引入亚稳态，另一方面按下和释放瞬间的抖动会被误判为多次按键。本设计先用两个触发器把 `din` 同步到时钟域，再将同步后的采样值与当前稳定状态 `stable_state` 比较；只有当两者连续不同达到 `CNT_MAX` 个周期时，才确认按键状态真的发生了翻转。默认参数 `CNT_MAX=1000000`，对应 100 MHz 时钟下约 10 ms 的稳定确认时间，因此持续时间较短的抖动脉冲会在计数尚未达到阈值前被滤除。

状态一旦确认翻转，`level` 输出新的稳定电平；如果新稳定电平为高，则额外输出一个时钟周期的 `pulse`。这样后级模块既可以通过 `level` 判断按键当前是否处于按下状态，也可以通过 `pulse` 只对“一次有效按下事件”响应。长按期间 `level` 会保持为 1，但 `pulse` 不会重复出现；释放过程同样要经过稳定确认，但不会产生上升沿脉冲，因此不会把一次物理按键动作分裂成多次 START 或 REACT 事件。

**`debounce_onepulse` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `CNT_MAX` | parameter | integer | 默认 1000000 | 输入需连续稳定的周期数 |
| `CNT_W` | parameter | integer | 默认 20 | 稳定计数器位宽 |
| `clk` | input | 1 | 100 MHz | 同步和计数时钟 |
| `rst_n` | input | 1 | 低有效 | 消抖模块复位 |
| `din` | input | 1 | 异步机械按键 | 原始按键输入 |
| `level` | output | 1 | 消抖后稳定电平 | 按键当前稳定状态 |
| `pulse` | output | 1 | 单周期脉冲 | 稳定上升沿事件 |

按键同步、消抖和单脉冲产生的核心代码如下（`rtl/debounce_onepulse.v`）：

```verilog
sync_ff0 <= din;
sync_ff1 <= sync_ff0;
pulse    <= 1'b0;

if (sync_ff1 == stable_state) begin
    cnt <= {CNT_W{1'b0}};
end else begin
    if (cnt == CNT_MAX - 1) begin
        cnt          <= {CNT_W{1'b0}};
        stable_state <= sync_ff1;
        if (sync_ff1) begin
            pulse <= 1'b1;
        end
    end else begin
        cnt <= cnt + {{(CNT_W-1){1'b0}}, 1'b1};
    end
end
```

#### 2.2.4 随机等待模块

`rng_lfsr` 使用 16 位 Fibonacci LFSR，反馈为 `lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]`。如果种子为 0 或运行中进入 0，则强制恢复为非零种子，避免锁死。主控模块将随机数映射为：

**`rng_lfsr` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `SEED` | parameter | 16 | 非零优先 | LFSR 初始种子 |
| `clk` | input | 1 | 100 MHz | LFSR 更新时钟 |
| `rst_n` | input | 1 | 低有效 | LFSR 复位 |
| `rnd` | output | 16 | 每拍更新 | 伪随机序列输出 |

```text
random_wait_ms = 500 + (rnd % 4501)
```

LFSR 更新和范围映射如下，因此取值范围是 500 到 5000 ms。验证检查默认种子、零种子保护、采样序列不为零、映射范围和端点公式。

LFSR 和随机等待范围映射的核心代码如下（`rtl/rng_lfsr.v` 和 `rtl/main_fsm.v`）：

```verilog
assign feedback = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
assign rnd = lfsr;

if (lfsr == 16'h0000) begin
    lfsr <= 16'h1ACE;
end else begin
    lfsr <= {lfsr[14:0], feedback};
end

assign random_wait_ms = 13'd500 + (rnd % 16'd4501);
```

#### 2.2.5 历史平均模块

`history_avg3` 只在 `push_valid` 为 1 时写入新样本，失败测试不会产生该写入脉冲。模块内部保存最近三个有效样本，`valid_count` 少于 3 时按已有样本数求平均，达到 3 后使用滑动窗口。写入更新和平均计算如下。验证覆盖 0/1/2/3 个样本、整数除法截断、第四/第五个样本滑动更新、复位清除。

**`history_avg3` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `clk` | input | 1 | 100 MHz | 历史寄存器时钟 |
| `rst_n` | input | 1 | 低有效 | 历史记录复位 |
| `push_valid` | input | 1 | 单周期写入脉冲 | 有效成绩写入使能，失败不拉高 |
| `push_value_ms` | input | 13 | 与 `push_valid` 同拍有效 | 新的有效反应时间 |
| `avg_ms` | output | 13 | 组合平均输出 | 最近最多三次有效成绩平均 |
| `valid_count` | output | 2 | 0 到 3 | 当前有效样本数 |

最近三次有效成绩的滑动窗口和平均值计算核心代码如下（`rtl/history_avg3.v`）：

```verilog
else if (push_valid) begin
    case (valid_count)
        2'd0: begin
            v0          <= push_value_ms;
            valid_count <= 2'd1;
        end
        2'd1: begin
            v1          <= v0;
            v0          <= push_value_ms;
            valid_count <= 2'd2;
        end
        default: begin
            v2          <= v1;
            v1          <= v0;
            v0          <= push_value_ms;
            valid_count <= 2'd3;
        end
    endcase
end

case (valid_count)
    2'd0: avg_ms = 13'd0;
    2'd1: avg_ms = v0;
    2'd2: avg_ms = ({2'd0, v0} + {2'd0, v1}) / 15'd2;
    default: avg_ms = ({2'd0, v0} + {2'd0, v1} + {2'd0, v2}) / 15'd3;
endcase
```

#### 2.2.6 主控集成模块

`main_fsm` 将各子模块连成完整数据通路。它负责实例化 tick、消抖、LFSR、计时器、历史平均和状态机；同时把显示值拆分为千百十个位，将显示模式映射为七段符号码，并把 `disp_mode`、本次显示值和平均值导出给 VGA。关键连接关系如下。

**`main_fsm` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `clk_100m` | input | 1 | 100 MHz | 主控、计时、显示扫描时钟 |
| `rst_n` | input | 1 | 低有效 | 内部同步逻辑复位 |
| `btn_start` | input | 1 | 异步输入，经内部消抖 | START 原始按键 |
| `btn_react` | input | 1 | 异步输入，经内部消抖 | REACT 原始按键 |
| `seg` | output | 7 | `scan_tick` 扫描 | 七段段选 |
| `dp` | output | 1 | `scan_tick` 扫描 | 小数点，保持关闭 |
| `an` | output | 4 | `scan_tick` 扫描 | 七段位选 |
| `vga_disp_mode` | output | 3 | 100 MHz 状态输出 | VGA/LED 使用的显示模式 |
| `vga_disp_value_ms` | output | 13 | 100 MHz 状态输出 | 本次结果或显示值，单位 ms |
| `vga_avg_ms` | output | 13 | 100 MHz 状态输出 | 最近有效成绩平均值 |
| `vga_avg_count` | output | 2 | 100 MHz 状态输出 | 当前有效历史样本数，范围 0 到 3 |

集成 testbench 使用缩短后的分频和消抖参数，在保持模块关系不变的前提下降低仿真时间。测试覆盖复位、等待显示、提示显示、0 ms/99 ms/提前反应失败、100 ms 有效边界、三次有效平均、第四次滑动平均、超时失败和失败不更新历史；验证方法小节列出代表性检查代码。

主控模块中各核心模块的连接方式如下（`rtl/main_fsm.v`）：

```verilog
timer_ms u_timer_ms (
    .clk(clk_100m),
    .rst_n(rst_n),
    .clr(timer_clr_pulse),
    .en(timer_enable),
    .ms_tick(ms_tick),
    .value_ms(timer_value_ms),
    .timeout_pulse(timer_timeout_pulse)
);

reaction_fsm u_fsm (
    .start_pulse(start_pulse),
    .start_level(start_level),
    .react_pulse(react_pulse),
    .ms_tick(ms_tick),
    .random_wait_ms(random_wait_ms),
    .timer_value_ms(timer_value_ms),
    .timer_timeout_pulse(timer_timeout_pulse),
    .hist_push_pulse(hist_push_pulse),
    .hist_value_ms(hist_value_ms),
    .disp_mode(disp_mode),
    .disp_value_ms(disp_value_ms)
);

assign vga_disp_mode     = disp_mode;
assign vga_disp_value_ms = disp_value_ms;
assign vga_avg_ms        = avg_ms;
assign vga_avg_count     = avg_count;
assign digit_codes = {d3, d2, d1, d0};
```

#### 2.2.7 七段数码管显示模块

七段显示由 `seg_decode` 和 `seg_mux_driver` 组成。`seg_decode` 将 5 位符号码转换为 Basys 3 低有效段选，支持 0 到 9、横线、竖线近似、F/a/i/L 和空白。`seg_mux_driver` 以 `scan_tick` 轮流选通四个低有效位选，关闭小数点；关键译码和显示模式映射如下。

**`seg_decode` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `code` | input | 5 | 组合输入 | 数字或符号编码 |
| `seg` | output | 7 | 组合输出，低有效 | Basys 3 七段段码 |

**`seg_mux_driver` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `clk` | input | 1 | 100 MHz | 扫描状态寄存器时钟 |
| `rst_n` | input | 1 | 低有效 | 扫描状态复位 |
| `scan_tick` | input | 1 | 单周期 clock enable | 切换当前显示位 |
| `digit_codes` | input | 20 | `{d3,d2,d1,d0}` | 四位 5 bit 符号码 |
| `an` | output | 4 | 低有效 | 当前选通的数码管位 |
| `seg` | output | 7 | 低有效 | 当前位对应段码 |
| `dp` | output | 1 | 低有效 | 小数点，本设计固定关闭 |

主控模块把状态机的显示模式转换为四位符号码的核心代码如下（`rtl/main_fsm.v`）：

```verilog
case (disp_mode)
    DM_IDLE,
    DM_DASH: begin
        d3 = C_DASH; d2 = C_DASH; d1 = C_DASH; d0 = C_DASH;
    end
    DM_BAR: begin
        d3 = C_BAR; d2 = C_BAR; d1 = C_BAR; d0 = C_BAR;
    end
    DM_FAIL: begin
        d3 = C_F; d2 = C_A; d1 = C_I; d0 = C_L;
    end
    DM_VALUE,
    DM_AVG: begin
        d3 = {1'b0, thousands};
        d2 = {1'b0, hundreds};
        d1 = {1'b0, tens};
        d0 = {1'b0, ones};
    end
    default: begin
        d3 = C_DASH; d2 = C_DASH; d1 = C_DASH; d0 = C_DASH;
    end
endcase
```

符号码到低有效七段码的关键译码如下（`rtl/seg_decode.v`）：

```verilog
case (code)
    5'd0:  seg = 7'b1000000;
    5'd1:  seg = 7'b1111001;
    5'd8:  seg = 7'b0000000;
    5'd9:  seg = 7'b0010000;
    5'd10: seg = 7'b0111111; // '-'
    5'd11: seg = 7'b1111001; // '|', approximated as '1'
    5'd12: seg = 7'b0001110; // 'F'
    5'd13: seg = 7'b0001000; // 'a'
    5'd14: seg = 7'b1111011; // 'i'
    5'd15: seg = 7'b1000111; // 'L'
    default: seg = 7'b1111111; // blank
endcase
```

| 显示阶段 | 四位内容 | RTL 映射位置 | 说明 |
|---|---|---|---|
| 空闲/等待 | `----` | `rtl/main_fsm.v` | 与 PDF 的等待符号一致 |
| 提示反应 | `||||` | `rtl/main_fsm.v` | 竖线用数字 1 的段码近似 |
| 失败 | `FaiL` | `rtl/main_fsm.v` | 对应提前、过快、超时失败 |
| 本次结果 | `0000-5000` | `rtl/main_fsm.v` | 四位十进制，含前导 0 |
| 平均值 | `0000-5000` | `rtl/main_fsm.v` | 最近三次有效成绩平均 |

验证覆盖所有数字和符号译码、位选扫描顺序、扫描回绕和复位。

#### 2.2.8 VGA 显示模块

VGA 子系统分为时序和内容两部分。`vga_timing` 默认参数为 640x480 可见区、水平前肩 16、同步 96、后肩 48、垂直前肩 10、同步 2、后肩 33，总时序为 800x525。它输出水平/垂直计数、低有效同步信号和 active 区标志。顶层通过 `pixel_stb` 将 100 MHz 时钟四分频为约 25 MHz 像素节拍。关键时序代码如下。

`vga_display` 根据 `disp_mode` 选择不同文字和颜色，完成动态居中、字符选择、字体 ROM 查询和像素颜色输出。等待、提示、失败、结果和平均值画面的文字与颜色由表格和代码共同说明。

**`vga_timing` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `H_ACTIVE`<br>`H_FP/H_SYNC/H_BP` | parameter | integer | 默认 640/16/96/48 | 水平有效区、前肩、同步、后肩 |
| `V_ACTIVE`<br>`V_FP/V_SYNC/V_BP` | parameter | integer | 默认 480/10/2/33 | 垂直有效区、前肩、同步、后肩 |
| `clk` | input | 1 | 100 MHz | 计数寄存器时钟 |
| `rst_n` | input | 1 | 低有效 | 时序发生器复位 |
| `pixel_stb` | input | 1 | 单周期 clock enable | 像素节拍，顶层四分频得到约 25 MHz |
| `hsync` | output | 1 | 低有效 | VGA 水平同步 |
| `vsync` | output | 1 | 低有效 | VGA 垂直同步 |
| `h_active` | output | 1 | 可见区标志 | 当前水平坐标是否在 0 到 639 |
| `v_active` | output | 1 | 可见区标志 | 当前垂直坐标是否在 0 到 479 |
| `hcount` | output | 11 | 0 到 799 | 水平像素计数 |
| `vcount` | output | 11 | 0 到 524 | 垂直行计数 |

**`vga_display` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `clk` | input | 1 | 100 MHz | 内容寄存和像素输出时钟 |
| `rst_n` | input | 1 | 低有效 | 显示内容复位 |
| `pixel_stb` | input | 1 | 单周期 clock enable | 像素输出更新节拍 |
| `hcount` | input | 11 | 与 VGA 时序同步 | 当前水平坐标 |
| `vcount` | input | 11 | 与 VGA 时序同步 | 当前垂直坐标 |
| `h_active` | input | 1 | 可见区标志 | 水平 active 区 |
| `v_active` | input | 1 | 可见区标志 | 垂直 active 区 |
| `disp_mode` | input | 3 | 状态机显示模式 | 选择等待、提示、失败、结果或平均画面 |
| `disp_value_ms` | input | 13 | 结果页有效 | 本次显示毫秒值 |
| `avg_ms` | input | 13 | 平均页有效 | 最近三次有效平均值 |
| `avg_count` | input | 2 | 平均页辅助信息 | 有效历史样本数 |
| `vga_r/g/b` | output | 各 4 | 组合/寄存像素输出 | VGA RGB 分量 |

VGA 时序发生器的总周期、同步区间和低有效同步输出的核心代码如下（`rtl/vga_timing.v`）：

```verilog
localparam H_TOTAL     = H_ACTIVE + H_FP + H_SYNC + H_BP;   // 800
localparam V_TOTAL     = V_ACTIVE + V_FP + V_SYNC + V_BP;   // 525
localparam HSYNC_START = H_ACTIVE + H_FP;                    // 656
localparam HSYNC_END   = HSYNC_START + H_SYNC;               // 752
localparam VSYNC_START = V_ACTIVE + V_FP;                    // 490
localparam VSYNC_END   = VSYNC_START + V_SYNC;               // 492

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
```

图示对应的 Markdown 摘要如下，重点标出可见区、同步脉冲区间以及顶层 VGA 管脚输出与内部原始时序之间的对应关系。

VGA 水平方向时序摘要：

```text
hcount: 0              640  656          752      800
        | Active 640 | FP | HSYNC low 96 | BP 48 |

h_active(raw): 可见区为高，blanking 区为低
hsync(raw):    656..751 为低有效同步脉冲，其余区间为高
vga_hs(pin):   basys3_top 将 raw hsync 再打一拍后输出到 VGA 管脚
pixel_stb:     每个脉冲推进一个 hcount
```

- 0 到 639 为可见区，640 到 655 为水平前肩。
- 656 到 751 为低有效 HSYNC 同步脉冲。
- 752 到 799 为水平后肩，一行共 800 个像素计数。
- `vga_timing` 在同一时钟块内用旧 `hcnt` 计算 raw 同步与 active，testbench 按一拍寄存相位检查。
- `basys3_top` 又将 raw 同步和 RGB 一起打一拍输出到 VGA 管脚。

VGA 垂直方向时序摘要：

```text
vcount: 0            480 490  492      525
        | Active 480 | FP | VSYNC low 2 | BP 33 |

v_active(raw): 可见区为高，blanking 区为低
vsync(raw):    490..491 为低有效同步脉冲，其余区间为高
vga_vs(pin):   basys3_top 将 raw vsync 再打一拍后输出到 VGA 管脚
line wrap:     hcount 完成 800 个像素后，vcount 前进一行
```

- 0 到 479 为可见区，480 到 489 为垂直前肩。
- 490 到 491 为低有效 VSYNC 同步脉冲。
- 492 到 524 为垂直后肩，一帧共 525 行。
- 顶层 `vga_vs` 与 `vga_hs` 一样经过一拍寄存，与 RGB 输出相位对齐。

| 模式 | VGA 文字 | 背景/前景 | RTL 位置 |
|---|---|---|---|
| `DM_IDLE` | `PRESS BTNC TO START!` | 浅蓝/白 | `rtl/vga_display.v` |
| `DM_DASH` | `WAIT...` | 浅蓝/白 | `rtl/vga_display.v` |
| `DM_BAR` | `PRESS BTNU!!!` | 红/黄 | `rtl/vga_display.v` |
| `DM_FAIL` | `FAIL` | 深红/亮红 | `rtl/vga_display.v` |
| `DM_VALUE` | `<time> MS` | 浅绿/黑 | `rtl/vga_display.v` |
| `DM_AVG` | `AVG <time> MS` | 浅绿/黑 | `rtl/vga_display.v` |

VGA 内容模块按显示模式生成文字和颜色，核心代码如下（`rtl/vga_display.v`）：

```verilog
case (disp_mode)
    DM_DASH: begin
        main_chars[0] = C_W; main_chars[1] = C_A;
        main_chars[2] = C_I; main_chars[3] = C_T;
        main_chars[4] = C_DOT; main_chars[5] = C_DOT; main_chars[6] = C_DOT;
        main_len    = 4'd7;
        main_fg     = COLOR_FG_WAIT;
        main_bg     = COLOR_BG_WAIT;
    end
    DM_BAR: begin
        main_chars[0] = C_P; main_chars[1] = C_R; main_chars[2] = C_E;
        main_chars[3] = C_S; main_chars[4] = C_S; main_chars[5] = C_SPACE;
        main_chars[6] = C_B; main_chars[7] = C_T; main_chars[8] = C_N;
        main_chars[9] = C_U; main_chars[10] = C_EXCL;
        main_chars[11] = C_EXCL; main_chars[12] = C_EXCL;
        main_len    = 4'd13;
        main_fg     = COLOR_FG_GO;
        main_bg     = COLOR_BG_GO;
    end
    DM_FAIL: begin
        main_chars[0] = C_F; main_chars[1] = C_A;
        main_chars[2] = C_I; main_chars[3] = C_L;
        main_len    = 4'd4;
        main_fg     = COLOR_FG_FAIL;
        main_bg     = COLOR_BG_FAIL;
    end
    DM_VALUE: begin
        main_chars[0] = (val_1000 != 4'd0) ? val_1000[3:0] : C_SPACE;
        main_chars[1] = (val_1000 != 4'd0 || val_100 != 4'd0) ? val_100[3:0] : C_SPACE;
        main_chars[2] = (val_1000 != 4'd0 || val_100 != 4'd0 || val_10 != 4'd0) ? val_10[3:0] : C_SPACE;
        main_chars[3] = val_1[3:0];
        main_chars[5] = C_M; main_chars[6] = C_S;
        main_len    = 4'd8;
    end
    DM_AVG: begin
        main_chars[0] = C_A; main_chars[1] = C_V;
        main_chars[2] = C_G; main_chars[3] = C_SPACE;
        main_chars[4] = (avg_1000 != 4'd0) ? avg_1000[3:0] : C_SPACE;
        main_chars[5] = (avg_1000 != 4'd0 || avg_100 != 4'd0) ? avg_100[3:0] : C_SPACE;
        main_chars[6] = (avg_1000 != 4'd0 || avg_100 != 4'd0 || avg_10 != 4'd0) ? avg_10[3:0] : C_SPACE;
        main_chars[7] = avg_1[3:0];
        main_chars[9] = C_M; main_chars[10] = C_S;
        main_len    = 4'd11;
    end
endcase
```

像素输出阶段在空白区输出黑色，在文字区域根据字体 ROM 的像素位选择前景色或背景色，核心代码如下（`rtl/vga_display.v`）：

```verilog
if (!h_active || !v_active) begin
    vga_r = 4'h0;
    vga_g = 4'h0;
    vga_b = 4'h0;
end else if (in_main && main_col < main_len && main_row == 6'd0) begin
    cur_char = main_chars[main_col];
    cur_glyph = font_glyph(cur_char, font_row);
    pixel_on = cur_glyph[3'd7 - bit_sel];
    fg_color = main_fg;
    bg_color = main_bg;

    if (pixel_on)
        {vga_r, vga_g, vga_b} = fg_color;
    else
        {vga_r, vga_g, vga_b} = bg_color;
end else begin
    {vga_r, vga_g, vga_b} = default_bg;
end
```

VGA 验证分为两类。时序 testbench 检查 pixel enable 门控、800x525 计数范围、可见区、hsync/vsync 的低有效区间、行回绕和帧回绕。显示 testbench 检查每种模式的文字长度、居中位置、字符内容、颜色、blanking 期间黑色输出、前景像素非空，以及 0、7、99、100、999、1000、5000 的数字拆分；验证方法小节列出代表性检查代码。

#### 2.2.9 板级顶层模块

`basys3_top` 是板级顶层。它完成复位取反、按键语义映射、主控实例化、VGA 时序与内容模块实例化、VGA 输出按 `pixel_stb` 对齐寄存，以及提示态 LED 全亮控制。板级连接关系如下。

**`basys3_top` 接口**

| 信号名 | 方向 | 位宽 | 时钟域/有效条件 | 含义 |
|---|---|---:|---|---|
| `clk_100m` | input | 1 | 板载 100 MHz | 全系统主时钟 |
| `btnC` | input | 1 | 异步板级输入 | START 按键，进入测试和切换显示页 |
| `btnU` | input | 1 | 异步板级输入 | REACT 按键，提示后记录反应 |
| `btnD` | input | 1 | 异步板级输入，高有效 | 板级复位，顶层取反为内部 `rst_n` |
| `seg` | output | 7 | 七段扫描输出，低有效 | 七段管段选 `{a,b,c,d,e,f,g}` |
| `dp` | output | 1 | 七段扫描输出，低有效 | 小数点，本设计保持关闭 |
| `an` | output | 4 | 七段扫描输出，低有效 | 四位数码管位选 |
| `vga_r/g/b` | output | 各 4 | `pixel_stb` 对齐寄存输出 | VGA 12 位 RGB |
| `vga_hs` | output | 1 | `pixel_stb` 对齐寄存输出，低有效同步 | VGA 水平同步 |
| `vga_vs` | output | 1 | `pixel_stb` 对齐寄存输出，低有效同步 | VGA 垂直同步 |
| `led` | output | 16 | 组合输出 | 提示态全亮，其余状态关闭 |

**Basys 3 板级引脚语义映射**

| 板级资源 | RTL 端口 | 设计语义 | 有效电平/说明 |
|---|---|---|---|
| BTNC | `btnC` | START | 高有效，内部消抖后作为开始/切换键 |
| BTNU | `btnU` | REACT | 高有效，内部消抖后作为反应键 |
| BTND | `btnD` | RESET | 高有效，顶层取反为低有效 `rst_n` |
| 四位七段管 | `seg`, `dp`, `an` | 基本结果显示 | 段选、位选、小数点均低有效 |
| VGA 接口 | `vga_r/g/b`, `vga_hs`, `vga_vs` | 增强文字显示 | 12 位 RGB，同步信号低有效 |
| LD0-LD15 | `led` | 提示灯 | `DM_BAR` 提示态全亮 |

顶层 testbench 使用 `defparam` 缩短分频和消抖时间，检查板级复位、按键映射、七段扫描、进入提示态后 LED 全亮、正常反应后 LED 关闭、结果到平均再到下一轮的 START 流程，以及 VGA 同步信号活动。

板级顶层的复位、按键映射、VGA 流水和 LED 提示连接如下（`rtl/basys3_top.v`）：

```verilog
assign rst_n = ~btnD;
assign pixel_stb = (pix_div == 2'd3);

main_fsm u_main_fsm (
    .clk_100m(clk_100m),
    .rst_n(rst_n),
    .btn_start(btnC),
    .btn_react(btnU),
    .seg(seg),
    .dp(dp),
    .an(an),
    .vga_disp_mode(disp_mode),
    .vga_disp_value_ms(disp_value_ms),
    .vga_avg_ms(avg_ms),
    .vga_avg_count(avg_count)
);

vga_timing u_vga_timing (
    .clk(clk_100m),
    .rst_n(rst_n),
    .pixel_stb(pixel_stb),
    .hsync(vga_hs_raw),
    .vsync(vga_vs_raw),
    .h_active(vga_h_active),
    .v_active(vga_v_active),
    .hcount(vga_hcount),
    .vcount(vga_vcount)
);

always @(posedge clk_100m or negedge rst_n) begin
    if (!rst_n) begin
        vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'h0;
        vga_hs <= 1'b1; vga_vs <= 1'b1;
    end else if (pixel_stb) begin
        vga_r <= vga_r_raw; vga_g <= vga_g_raw; vga_b <= vga_b_raw;
        vga_hs <= vga_hs_raw; vga_vs <= vga_vs_raw;
    end
end

assign led = (disp_mode == 3'd1) ? 16'hFFFF : 16'h0000;
```

#### 2.2.10 验证方法、激励和结果说明

Testbench 也采用 Verilog-HDL。仿真验证覆盖单元模块、状态机、主控集成、VGA 以及板级顶层场景，既检查功能正确性，也检查关键边界条件。

一次有效测试的 RTL 状态、显示模式与采样时序关系可概括如下：

```text
START level   ____|--------|________________________________
start_pulse   ___|_|________________________________________

RTL state     S_IDLE | S_WAIT_RANDOM | S_PROMPT | S_SHOW_RESULT
disp_mode     DM_IDLE| DM_DASH        | DM_BAR   | DM_VALUE
VGA text      PRESS  | WAIT...        | PRESS    | xxx MS

REACT level   _______________________|-----|________________
react_pulse   _______________________|_|____________________
timer         wait not counted       |<-- 100..5000 ms -->|
```

边界划分如下：

```mermaid
flowchart LR
    EARLY["提示前 REACT"] --> FAIL["Fail"]
    PROMPT["提示出现<br/>timer = 0"] --> FAST["0-99 ms<br/>过快失败"]
    PROMPT --> VALID["100-5000 ms<br/>有效成绩"]
    PROMPT --> SLOW["5001 ms 或 timeout<br/>超时失败"]
```

关键边界测试不是只检查“能跑通”，而是直接针对 99/100/5000/5001 ms 和超时脉冲。反应状态机 Testbench 的代表性检查代码如下（`tb/tb_reaction_fsm.v`）：

```verilog
enter_prompt(13'd3);
react_with_value(13'd99);
check_show_fail("99ms reaction fail");
tb_check_eq32(last_result_ms, 99, "99ms fail records 99");

enter_prompt(13'd3);
react_with_value(13'd100);
tb_check_eq32(state, S_SHOW_RESULT, "100ms reaction reaches result");
tb_check_eq1(last_fail, 1'b0, "100ms is valid");
tb_check_eq32(disp_mode, DM_VALUE, "valid result display is VALUE");
tb_check_eq32(disp_value_ms, 100, "valid result display value");

enter_prompt(13'd3);
react_with_value(13'd5000);
tb_check_eq1(last_fail, 1'b0, "5000ms is valid boundary");
tb_check_eq32(disp_value_ms, 5000, "5000ms displayed as value");

enter_prompt(13'd3);
react_with_value(13'd5001);
check_show_fail("5001ms reaction fail");

timer_value_ms = 13'd5001;
timer_timeout_pulse = 1'b1;
cycle;
check_show_fail("timeout pulse fail");
```

主控集成 Testbench 检查失败不更新历史、三次有效平均和第四次滑动平均，代表性检查代码如下（`tb/tb_main_fsm.v`）：

```verilog
tap_react_clean;
wait_for_state(S_SHOW_RESULT, 200, "early reaction reaches result");
tb_check_eq1(dut.u_fsm.last_fail, 1'b1, "early reaction fails");
tb_check_eq32(vga_avg_count, 0, "early fail did not update history");

run_valid_round(100, s1);
tb_check_eq32(vga_avg_count, 1, "100ms valid updates history count one");
tb_check_eq32(vga_avg_ms, s1, "average equals first valid value");

run_valid_round(250, s2);
expected_avg = (s1 + s2) / 2;
tb_check_eq32(vga_avg_ms, expected_avg, "average over first two valid values");

run_valid_round(500, s3);
expected_avg = (s1 + s2 + s3) / 3;
tb_check_eq32(vga_avg_ms, expected_avg, "average over three valid values");

run_valid_round(1000, s4);
expected_avg = (s2 + s3 + s4) / 3;
tb_check_eq32(vga_avg_ms, expected_avg, "average slides to latest three values");

wait_ms_ticks(5002);
wait_for_state(S_SHOW_RESULT, 1000, "timeout reaches result");
tb_check_eq1(dut.u_fsm.last_fail, 1'b1, ">5000ms timeout fails");
tb_check_eq32(vga_avg_count, 3, "timeout fail does not update history count");
```

VGA 显示 Testbench 对文字布局、颜色、前景像素和数值拆分进行检查，代表性检查代码如下（`tb/tb_vga_display.v`）：

```verilog
check_layout(DM_IDLE,  5'd20, 11'd80,  "IDLE layout");
check_layout(DM_DASH,  5'd7,  11'd236, "WAIT layout");
check_layout(DM_BAR,   5'd13, 11'd164, "PROMPT layout");
check_layout(DM_FAIL,  5'd4,  11'd272, "FAIL layout");

disp_mode = DM_BAR;
settle;
count_foreground_hits(12'hFF0, dut.main_left, 11'd200, dut.main_px_w, fg_hits);
tb_check_true(fg_hits > 0, "PROMPT text has yellow foreground pixels");

check_value_chars(13'd0, "value 0");
check_value_chars(13'd99, "value 99");
check_value_chars(13'd100, "value 100");
check_value_chars(13'd5000, "value 5000");

check_avg_chars(13'd0, "avg 0");
check_avg_chars(13'd1000, "avg 1000");
check_avg_chars(13'd5000, "avg 5000");
```

表格总结 Testbench 覆盖范围。`tb_reaction_fsm.v`、`tb_main_fsm.v`、`tb_start_armed.v` 和 `tb_basys3_top.v` 中有部分检查读取内部状态信号，例如 `dut.u_fsm.state`。这些观测用于提高边界覆盖和问题定位能力；最终结论是，本项目明确要求和主要边界已通过 ModelSim 回归验证，并已完成 Vivado 综合和实现。

| Testbench | 覆盖内容 |
|---|---|
| `tb_tick_gen.v` | 分频周期、单周期 tick、复位后重新计数 |
| `tb_debounce_onepulse.v` | 短毛刺过滤、稳定阈值、长按不重复触发、释放、重复按键、复位 |
| `tb_timer_ms.v` | 清零优先级、使能门控、5000 有效边界、5001 超时、脉冲宽度、饱和 |
| `tb_history_avg3.v` | 0/1/2/3 样本平均、整数截断、最近三次滑动窗口、复位 |
| `tb_rng_lfsr.v` | 种子加载、零种子保护、非零运行、随机等待范围和端点映射 |
| `tb_seg_display.v` | 数字和符号译码、FaiL、低有效位选扫描、小数点关闭、扫描回绕 |
| `tb_reaction_fsm.v` | 状态转换、START 释放推进、提前反应、0/99/100/5000/5001 ms、超时、历史写入脉冲 |
| `tb_start_armed.v` | START 长按、短按过滤、抖动、WAIT/PROMPT 中 START 忽略、复位时 armed 清除 |
| `tb_main_fsm.v` | 消抖后的完整流程、随机范围、失败/有效结果、最近三次平均、七段显示、VGA 状态导出 |
| `tb_vga_timing.v` | 800x525 时序、可见区、hsync/vsync 区、行/帧回绕、pixel_stb 保持 |
| `tb_vga_display.v` | 各模式文字、居中、颜色、blanking 黑色、前景像素、数值/平均值数字拆分 |
| `tb_basys3_top.v` | 板级复位、按键映射、LED 提示、七段扫描、VGA 同步活动、结果/平均/下一轮流程 |

回归验证按单元模块、状态机、集成逻辑、VGA 和顶层场景分层组织，便于在出现问题时快速定位。

### 2.3 综合与实现

#### 2.3.1 Vivado 流程、约束和报告总览

Vivado 工程使用器件 `xc7a35tcpg236-1`，顶层模块为 `basys3_top`。本次非仿真全流程已经完成，综合、实现和 bitstream 生成均通过。Vivado 工程与源码目录分离，工程引用本项目源码目录中的 RTL、约束和脚本文件。

时钟约束为 100 MHz。由于 VGA 输出寄存器只在 `pixel_stb` 有效时更新，而 `pixel_stb` 为 100 MHz 时钟下的四分频使能，因此约束文件对 VGA 输出寄存器设置 4 周期 setup 和 3 周期 hold 的多周期路径。这样写约束的目的，是让 Vivado 按真实的像素更新节拍分析 VGA 输出寄存器，而不是把这些输出路径误认为每个 10 ns 主时钟周期都必须更新一次。

关键时钟、多周期、按键和 VGA 引脚约束如下（`constraints/basys3_reaction.xdc`）：

```tcl
set_property -dict { PACKAGE_PIN W5 IOSTANDARD LVCMOS33 } [get_ports clk_100m]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk_100m]

set_multicycle_path -setup 4 -to [get_cells {vga_r_reg[*] vga_g_reg[*] vga_b_reg[*] vga_hs_reg vga_vs_reg}]
set_multicycle_path -hold  3 -to [get_cells {vga_r_reg[*] vga_g_reg[*] vga_b_reg[*] vga_hs_reg vga_vs_reg}]

set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports btnC] ;# START
set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS33 } [get_ports btnU] ;# REACT
set_property -dict { PACKAGE_PIN U17 IOSTANDARD LVCMOS33 } [get_ports btnD] ;# RESET

set_property -dict { PACKAGE_PIN G19 IOSTANDARD LVCMOS33 } [get_ports {vga_r[0]}]
set_property -dict { PACKAGE_PIN H19 IOSTANDARD LVCMOS33 } [get_ports {vga_r[1]}]
set_property -dict { PACKAGE_PIN J19 IOSTANDARD LVCMOS33 } [get_ports {vga_r[2]}]
set_property -dict { PACKAGE_PIN N19 IOSTANDARD LVCMOS33 } [get_ports {vga_r[3]}]
set_property -dict { PACKAGE_PIN P19 IOSTANDARD LVCMOS33 } [get_ports vga_hs]
set_property -dict { PACKAGE_PIN R19 IOSTANDARD LVCMOS33 } [get_ports vga_vs]
```

Vivado 输出的主要报告和对应结论如下。表中列出关键数字，随后对资源、约束、时序、实现质量和功耗分别分析。

| 报告类别 | 关键结果 | 工程结论 |
|---|---|---|
| 工程与流程摘要 | 顶层 `basys3_top`，器件 `xc7a35tcpg236-1`，综合、实现和 bitstream 均完成 | 非仿真 Vivado 流程已经完整完成 |
| 综合资源 | 综合后 LUT 为 1850，寄存器为 286，BRAM 和 DSP 为 0 | 设计规模小，主要消耗普通逻辑资源 |
| 实现资源 | 实现后 LUT 为 1801，寄存器为 286，IOB 为 46，BUFGCTRL 为 1 | 布局布线后资源仍然很低，IO 使用量相对最高 |
| 综合时序 | 综合后 WNS 为 0.682 ns，TNS 为 0，失败端点为 0 | 综合估计阶段满足 100 MHz 约束 |
| 实现时序 | 实现后 WNS 为 0.596 ns，TNS 为 0，失败端点为 0 | 布局布线后仍满足 100 MHz 约束 |
| 关键路径分析 | 最差路径为 `lfsr_reg[1]/C` 到 `wait_target_ms_reg[10]/D`，延迟 9.392 ns | 随机等待值生成是当前主要时序限制点 |
| 时钟交互 | 只有 `sys_clk_pin` 到 `sys_clk_pin`，分类为 Clean，约束为 Timed | 设计没有复杂跨时钟域路径 |
| DRC | Checks found 为 0 | 实现后没有 Vivado 设计规则错误 |
| Methodology | 44 条 TIMING-18 warning，均为 input/output delay 未设置 | 板级 IO 外部时序未完整建模 |
| 路由状态 | 2201 条可路由网络全部 routed，routing errors 为 0 | 布线完成，没有路由失败 |
| 功耗 | 片上功耗 0.084 W，动态 0.012 W，静态 0.072 W，置信度 Medium | 适合作为实现阶段估计，不能替代板级实测功耗 |
| Bitstream | `basys3_top.bit` 已生成，无 debug probe 文件 | 已具备下载到 Basys 3 的 bitstream 文件 |

#### 2.3.2 资源利用率分析

综合后与实现后的主要资源利用率如下：

| 资源 | 综合后使用量 | 综合后利用率 | 实现后使用量 | 实现后利用率 |
|---|---:|---:|---:|---:|
| Slice LUTs | 1850 | 8.89% | 1801 | 8.66% |
| Slice Registers | 286 | 0.69% | 286 | 0.69% |
| Block RAM Tile | 0 | 0.00% | 0 | 0.00% |
| DSPs | 0 | 0.00% | 0 | 0.00% |
| Bonded IOB | 46 | 43.40% | 46 | 43.40% |
| BUFGCTRL | 1 | 3.13% | 1 | 3.13% |

从资源构成看，本设计的主要消耗来自 LUT，而不是寄存器、BRAM 或 DSP。实现后 LUT 从 1850 降到 1801，说明优化和 LUT 合并后普通逻辑规模仍然很小。寄存器数量保持 286 个，说明设计以低速控制逻辑为主，没有大规模流水线或缓存结构。

BRAM 和 DSP 使用量为 0 是合理结果，因为 VGA 显示采用字符/区域组合逻辑生成，没有保存整帧图像；反应时间计算也只需要加法、比较和计数，不需要专用乘法资源。BUFGCTRL 只使用 1 个，对应全设计唯一的 100 MHz 主时钟。

IOB 使用量为 46，占 `xc7a35tcpg236-1` 可用 IOB 的 43.40%。这个比例高于 LUT 和寄存器比例，但原因明确，属于板级外设接口数量带来的占用：

| IO 类别 | 数量 | 信号 |
|---|---:|---|
| 时钟输入 | 1 | `clk_100m` |
| 按键输入 | 3 | `btnC`、`btnU`、`btnD` |
| 七段数码管 | 12 | `seg[6:0]`、`dp`、`an[3:0]` |
| LED | 16 | `led[15:0]` |
| VGA | 14 | `vga_r[3:0]`、`vga_g[3:0]`、`vga_b[3:0]`、`vga_hs`、`vga_vs` |
| 合计 | 46 | 与 Vivado IOB 统计一致 |

#### 2.3.3 约束质量和时钟关系分析

Vivado 时钟报告显示系统只有一个主时钟 `sys_clk_pin`，周期为 10.000 ns，频率为 100.000 MHz。实现后的 `clock_interaction_impl.rpt` 只存在 `sys_clk_pin -> sys_clk_pin` 一组时钟关系，WNS 为 0.60 ns，TNS 为 0.00 ns，失败端点为 0，分类为 Clean，约束为 Timed。这说明设计在 Vivado 静态时序分析中不是多时钟系统，不存在需要额外解释的跨时钟域时序组。

VGA 输出相关路径使用多周期约束，是本项目约束中最需要解释的一点。RTL 中 VGA 时序计数和输出寄存器都在 100 MHz 主时钟下运行，但像素更新由 `pixel_stb` 控制，实际每 4 个主时钟更新一次。因此，对 VGA 输出寄存器设置 `setup 4` 和 `hold 3` 是为了表达“4 个 100 MHz 周期形成一个像素节拍”的设计意图。如果不设置该约束，Vivado 会按单周期 10 ns 分析这些输出寄存器，分析模型会比真实更新节拍更紧。

同时，Methodology 报告中存在 44 条 TIMING-18 warning，内容都是 Missing input or output delay。这些 warning 覆盖按键输入、七段数码管、LED 和 VGA 输出等板级 IO，含义是 Vivado 没有拿到外部器件相对于 FPGA 时钟的 input/output delay 模型。对本项目来说，这不是 RTL 功能错误，也不是 DRC 失败；报告结论应区分内部时序和板级 IO 外部时序：内部同步逻辑和已给出的时序约束已经满足，板级 IO 的外部时序没有用 input/output delay 进行完整建模，显示兼容性和按键体验需要通过板级测试确认。

#### 2.3.4 静态时序闭合和关键路径分析

综合后和实现后的时序摘要如下：

| 项目 | 结果 |
|---|---:|
| 综合后 WNS | 0.682 ns |
| 实现后 WNS | 0.596 ns |
| 实现后 TNS | 0.000 ns |
| 实现后 TNS failing endpoints | 0 |
| 实现后 TNS total endpoints | 428 |
| 实现后 WPWS | 4.500 ns |
| 实现后 TPWS | 0.000 ns |
| 实现后 TPWS failing endpoints | 0 |
| 实现后 TPWS total endpoints | 287 |

实现后 WNS 从综合阶段的 0.682 ns 降到 0.596 ns，这是布局布线引入实际线延迟后的正常现象。关键点是 WNS 仍然为正，TNS 为 0，失败端点数为 0，因此当前设计在 100 MHz 主时钟约束下完成了时序闭合。0.596 ns 的裕量约为 10 ns 周期的 5.96%，不是极大的余量，但对于当前课程项目规模已经足够。

实现后最差路径如下：

| 项目 | 结果 |
|---|---|
| 起点 | `u_main_fsm/u_rng_lfsr/lfsr_reg[1]/C` |
| 终点 | `u_main_fsm/u_fsm/wait_target_ms_reg[10]/D` |
| 时钟关系 | `sys_clk_pin` 到 `sys_clk_pin`，Same Clock，Timed |
| 约束要求 | 10.000 ns |
| 数据路径延迟 | 9.392 ns |
| 逻辑延迟 | 5.839 ns，占 62.170% |
| 布线延迟 | 3.553 ns，占 37.830% |
| 逻辑级数 | 16 |
| 路由段数 | 11 |
| Slack | 0.596 ns |

这条路径从 LFSR 随机数寄存器出发，经过随机等待目标值计算逻辑，最终到达反应状态机中的 `wait_target_ms` 寄存器。路径中包含多级 `CARRY4` 和少量 LUT，说明主要开销来自随机数到 500 到 5000 ms 等待目标值的组合映射和范围变换，而不是七段显示、VGA 输出或按键消抖。若扩展更复杂的随机算法或等待时间计算，应优先关注随机等待值生成路径。优化方向包括把随机值映射拆成两拍、减少组合比较/加法级数，或者提前寄存中间结果。

#### 2.3.5 DRC、Methodology、路由和 IO 检查

实现阶段的设计质量检查结果如下：

| 检查项 | Vivado 结果 | 结论 |
|---|---|---|
| DRC | Checks found = 0 | 无设计规则错误 |
| Methodology | 44 条 TIMING-18 warning | 外部 IO 时序未完整建模 |
| Clock interaction | Clean, Timed | 单时钟内部路径 |
| Route status | routing errors = 0 | 全部可路由网络完成布线 |
| IO report | 46 个 IOB fixed | 引脚约束已落到板级管脚 |

DRC 为 0 是实现质量的强结论，说明 Vivado 没有发现阻止生成 bitstream 的设计规则问题。Route status 报告中 logical nets 为 3819，routable nets 为 2201，fully routed nets 为 2201，routing errors 为 0，说明所有需要布线的网络均已完成布线。Clock interaction 报告只有 `sys_clk_pin` 到 `sys_clk_pin` 的 Clean/Timed 关系，说明本设计在静态时序分析中是单时钟内部路径。

Methodology warning 需要单独说明，不能和 DRC 混为一谈。TIMING-18 的根本原因是没有给按钮、LED、七段数码管和 VGA 显示器建立严格的外部 setup/hold 模型。因此，Vivado 可以证明 FPGA 内部同步路径满足约束，但不能仅凭这些报告证明所有外部设备在所有物理条件下都满足板级时序。

#### 2.3.6 功耗估计、bitstream 和工程结论

实现后功耗估计如下：

| 项目 | 数值 |
|---|---:|
| Total On-Chip Power | 0.084 W |
| Dynamic | 0.012 W |
| Device Static | 0.072 W |
| Junction Temperature | 25.4 C |
| Effective TJA | 5.0 C/W |
| Max Ambient | 84.6 C |
| Confidence Level | Medium |

片上功耗中静态功耗为 0.072 W，占总功耗的大部分；动态功耗只有 0.012 W，其中 clocks 约 0.002 W，slice logic 约 0.005 W，signals 约 0.005 W，IO 小于 0.001 W。这与资源分析一致：设计逻辑规模小、没有 BRAM/DSP、只有一个 100 MHz 主时钟，因此动态功耗较低。

功耗报告的 Overall confidence level 为 Medium。其原因不是实现状态不足，报告中实现状态和时钟活动置信度为 High；主要限制是没有仿真活动文件，且 IO 和内部节点活动率没有完全由活动文件或手工参数指定。因此，0.084 W 应理解为 Vivado 基于默认/估计活动率给出的实现阶段片上功耗估计，不能替代万用表、电源监测或板级功耗仪得到的真实开发板功耗。

Bitstream 已生成，且未包含 ILA/VIO 等调试核，因此本次生成的是普通下载 bitstream。

综上，Vivado 报告能支持以下结论：本设计已经在 `xc7a35tcpg236-1` 上完成综合、布局布线和 bitstream 生成；资源占用低；单时钟 100 MHz 内部时序闭合；DRC 无错误；所有可路由网络完成布线。Vivado 报告不能单独证明实物显示器兼容性、真实按键体验和真实板级功耗，这些板级现象应以开发板下载和实物测试记录为准。

## 三、上板测试

下载 bitstream 后，按 BTND 复位，系统进入空闲状态。此时 VGA 显示启动提示，七段数码管显示横线，LED 关闭。按下并释放 BTNC 后，系统进入随机等待状态，七段数码管保持 `----`，VGA 显示 `WAIT...`。随机等待结束后进入提示状态，LED 全亮，七段数码管显示 `||||`，VGA 显示 `PRESS BTNU!!!`。被测试者看到提示后按 BTNU，系统进入结果状态。如果反应时间在 100 ms 到 5000 ms 内，则显示毫秒数；如果提前、过快或超时，则显示 `FaiL`/`FAIL`。结果状态下再次按 BTNC 显示最近三次有效成绩平均值；再按 BTNC 开始下一轮。

| 测试项目 | 记录内容 |
|---|---|
| 板级连接 | Basys 3 通过 USB-JTAG 下载 bitstream，BTNC/BTNU/BTND 分别作为 START/REACT/RESET，VGA 接口连接显示器。 |
| 空闲与等待显示 | 复位后进入空闲状态；按下并释放 BTNC 后进入随机等待状态，七段数码管显示 `----`，VGA 显示 `WAIT...`。 |
| 提示与反应显示 | 随机等待结束后进入提示状态，LED 全亮，七段数码管显示 `||||`，VGA 显示 `PRESS BTNU!!!`。 |
| 结果与平均显示 | 有效反应显示毫秒数；提前、过快或超时显示 `FaiL`/`FAIL`；结果页再次按 BTNC 显示最近三次有效成绩平均值。 |

### 3.1 调试记录和已知限制

从工具链结果看，Vivado 非仿真全流程已成功完成，综合、实现、bitstream 生成均通过，且实现后时序满足约束。ModelSim 回归覆盖了主要功能和边界条件。仿真和 Vivado 报告可以说明 RTL 逻辑和实现约束满足；真实开发板上的显示器兼容性、按键手感和实际操作效果以板级测试为准。

另外，本设计随机源为 LFSR，适合课程项目中的伪随机等待，但不是密码学意义上的真随机。功耗报告置信度为 Medium，没有使用板级实测电流数据。VGA 时序采用 25 MHz 近似像素节拍，帧率约为 59.52 Hz，常见 VGA 显示器一般可接受，实际显示效果以所连接显示器为准。

## 四、设计总结

本设计实现了人体反应测试仪的核心要求：START 启动、500 到 5000 ms 随机等待、提示后 1 ms 分辨率计时、100 到 5000 ms 有效范围、提前/过快/超时失败判定、"FaiL" 显示、最近三次有效成绩平均、七段数码管显示、VGA 显示和 LED 提示（附加功能）。

工程实现方面，Vivado 综合、实现和 bitstream 生成已经完成。实现后 WNS 为 0.596 ns，TNS 为 0，路由错误为 0，说明当前设计在给定约束下完成时序闭合。资源占用较低，未使用 BRAM 和 DSP，适合 Basys 3 的 Artix-7 器件。

可扩展方向包括：利用按键时间扰动 LFSR 以增强不可预测性；增加蜂鸣器或更丰富的灯光反馈；优化 VGA 界面，例如加入倒计时禁止提示、历史成绩列表或图形化结果；在板级实测中加入更多不同显示器和多名测试者的反应数据记录。

### 4.1 AI 工具使用说明

本项目过程中使用了 AI 辅助工具。AI 主要负责Testbench的编写、ModelSim/Vivado 自动化脚本整理，以及 LATEX 报告模板编写、各图表绘制。

AI 生成的内容没有直接作为最终提交结果，而是由人工结合 RTL 代码、ModelSim 仿真结果与实际上板测试结果进行核对和修改。

此外，VGA上具体字符显示的部分（比如，”W“应该对应显示那些像素）也由AI完成并由人工上板测试审核。

## 五、个人体会

本项目的重点不只是写出能够综合的 RTL，而是把要求拆成稳定、可验证、边界清楚的模块。按键消抖、随机等待、计时器和游戏状态机如果混写在一个大 always 块中，短期可能能跑，但边界条件会很难解释和验证。本设计把这些功能分开后，每个模块的责任更清楚，Testbench 也更容易做到有针对性。

另一个体会是，仿真通过和板级可实现是两个不同层面的结论。ModelSim 可以检查状态转换、计时边界和显示编码；Vivado 综合、实现、DRC、路由和静态时序报告则说明设计能否落到目标 FPGA 上。尤其是 VGA 输出路径使用像素使能而不是独立像素时钟，需要在约束中明确多周期关系，否则时序报告无法准确表达设计意图。

本项目的一个直接体会是，设计实现与验证分析必须同时推进。仅给出功能现象不足以支撑设计结论，更有说服力的做法是把要求、RTL 实现、仿真结果和工具报告对应起来，使每一项结论都有明确依据。

## 附录：主要文件说明

| 路径 | 说明 |
|---|---|
| `rtl/basys3_top.v` | FPGA 板级顶层，连接按键、复位、七段数码管、VGA 和 LED |
| `rtl/main_fsm.v` | 系统主控集成模块，实例化 tick、消抖、随机数、计时器、状态机、历史平均和七段显示 |
| `rtl/reaction_fsm.v` | 反应测试核心状态机，实现 START 流程、随机等待、提示、失败判定、结果和平均显示模式 |
| `rtl/tick_gen.v` | 产生 1 ms tick 和七段扫描 tick |
| `rtl/debounce_onepulse.v` | 按键同步、消抖和上升沿单脉冲模块 |
| `rtl/rng_lfsr.v` | 16 位 LFSR 伪随机数发生器 |
| `rtl/timer_ms.v` | 毫秒计时器，支持清零、使能、5000/5001 边界和超时脉冲 |
| `rtl/history_avg3.v` | 保存最近三次有效测量值并计算平均值 |
| `rtl/seg_decode.v` | 七段数码管符号译码 |
| `rtl/seg_mux_driver.v` | 四位七段数码管动态扫描驱动 |
| `rtl/vga_timing.v` | VGA 640x480 时序发生器 |
| `rtl/vga_display.v` | VGA 文字、颜色和像素输出模块 |
| `constraints/basys3_reaction.xdc` | Basys 3 时钟、按键、七段、VGA、LED 和 bitstream 约束 |
| `tb/*.v` | Verilog/Verilog-2001 testbench |
| `vivado_reports/` | Vivado 综合、实现、时序、功耗和 bitstream 报告归档 |

## 演示视频地址

为便于核对板级运行效果，演示视频链接如下。

| 演示内容 | 视频链接 |
| --- | --- |
| 正常游戏测试流程 | https://github.com/kevin-wu05/ASIC_PROJECT_2026/releases/download/Video/normal_test.mp4 |
| 两种测试失败的情况 | https://github.com/kevin-wu05/ASIC_PROJECT_2026/releases/download/Video/fail_test.mp4 |
| 重置当前测试进度，准备新的测试 | https://github.com/kevin-wu05/ASIC_PROJECT_2026/releases/download/Video/reset_test.mp4 |


