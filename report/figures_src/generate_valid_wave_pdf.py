from pathlib import Path

from reportlab.lib import colors
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.cidfonts import UnicodeCIDFont
from reportlab.pdfgen import canvas


OUT = Path(__file__).resolve().parents[1] / "figures" / "valid_wave_timing.pdf"


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    pdfmetrics.registerFont(UnicodeCIDFont("STSong-Light"))

    width, height = 820, 430
    c = canvas.Canvas(str(OUT), pagesize=(width, height))
    c.setTitle("Valid reaction test timing")

    dark = colors.HexColor("#204870")
    blue = colors.HexColor("#eaf3fb")
    yellow = colors.HexColor("#fff2cc")
    green = colors.HexColor("#e6f4ea")
    gray = colors.HexColor("#444444")
    light_gray = colors.HexColor("#f5f5f5")
    red = colors.HexColor("#b3261e")

    left = 130
    right = 772
    t0 = left
    t_press = 190
    t_release = 254
    t_wait_end = 504
    t_react = 622
    t_result_end = 744

    y_start_level = 350
    y_start_pulse = 318
    y_state = 278
    y_mode = 244
    y_disp = 210
    y_react_level = 154
    y_react_pulse = 120
    y_timer = 82

    def font(size, face="STSong-Light"):
        c.setFont(face, size)

    def label(x, y, text, size=10.5, align="right", color=colors.black):
        c.setFillColor(color)
        font(size)
        if align == "right":
            c.drawRightString(x, y, text)
        elif align == "center":
            c.drawCentredString(x, y, text)
        else:
            c.drawString(x, y, text)

    def row_label(y, text):
        label(left - 16, y - 4, text, size=10.5, align="right")

    def waveform(y, pulses, high=18):
        points = [(t0, y)]
        last = t0
        for start, end in pulses:
            points.extend([(start, y), (start, y + high), (end, y + high), (end, y)])
            last = end
        points.append((right, y))
        c.setStrokeColor(colors.black)
        c.setLineWidth(1.2)
        p = c.beginPath()
        p.moveTo(points[0][0], points[0][1])
        for x, yy in points[1:]:
            p.lineTo(x, yy)
        c.drawPath(p)

    def pulse_marker(x, y, height_marker=22, color=dark):
        c.setStrokeColor(color)
        c.setLineWidth(1.4)
        c.line(x, y, x, y + height_marker)
        c.line(x, y + height_marker, x + 18, y + height_marker)
        c.line(x + 18, y + height_marker, x + 18, y)

    def bar(x0, x1, y, h, fill, text, face="Helvetica", size=8.7):
        c.setFillColor(fill)
        c.setStrokeColor(dark)
        c.setLineWidth(1.1)
        c.rect(x0, y, x1 - x0, h, fill=1, stroke=1)
        c.setFillColor(colors.black)
        font(size, face)
        c.drawCentredString((x0 + x1) / 2, y + (h - size) / 2 + 1.2, text)

    def dashed_event(x, top_y, label_lines, color=gray):
        c.setStrokeColor(color)
        c.setDash(4, 3)
        c.setLineWidth(0.8)
        c.line(x, y_timer - 8, x, top_y)
        c.setDash()
        c.setFillColor(color)
        font(8.4)
        for i, line in enumerate(label_lines):
            c.drawCentredString(x, y_timer - 22 - i * 12, line)

    def callout(x, y, lines, color=dark, align="center"):
        c.setFillColor(color)
        font(8.7)
        for i, line in enumerate(lines):
            if align == "center":
                c.drawCentredString(x, y - i * 12, line)
            else:
                c.drawString(x, y - i * 12, line)

    c.setFillColor(colors.white)
    c.rect(0, 0, width, height, fill=1, stroke=0)

    label(width / 2, 406, "一次有效测试的 RTL 时序关系", size=13, align="center")
    label(
        width / 2,
        388,
        "WAIT 不计入反应时间；进入 S_PROMPT 时清零计时器；REACT 脉冲采样 timer_value_ms",
        size=9.5,
        align="center",
        color=gray,
    )

    row_label(y_start_level, "START 电平")
    waveform(y_start_level, [(t_press, t_release)], high=16)
    callout(t_release + 22, y_start_level + 23, ["START 按下后松开", "释放后进入 WAIT"], color=gray, align="left")

    row_label(y_start_pulse, "start_pulse")
    c.setStrokeColor(colors.black)
    c.setLineWidth(0.9)
    c.line(t0, y_start_pulse, right, y_start_pulse)
    pulse_marker(t_press, y_start_pulse)
    callout(t_press + 9, y_start_pulse + 26, ["稳定上升沿", "单拍"], color=dark)

    row_label(y_state + 9, "RTL 状态")
    bar(left, t_release, y_state, 22, blue, "S_IDLE", size=8.4)
    bar(t_release, t_wait_end, y_state, 22, blue, "S_WAIT_RANDOM", size=8.4)
    bar(t_wait_end, t_react, y_state, 22, yellow, "S_PROMPT", size=8.4)
    bar(t_react, t_result_end, y_state, 22, green, "S_SHOW_RESULT", size=8.4)

    row_label(y_mode + 9, "disp_mode")
    bar(left, t_release, y_mode, 22, light_gray, "DM_IDLE", size=8.4)
    bar(t_release, t_wait_end, y_mode, 22, blue, "DM_DASH", size=8.4)
    bar(t_wait_end, t_react, y_mode, 22, yellow, "DM_BAR", size=8.4)
    bar(t_react, t_result_end, y_mode, 22, green, "DM_VALUE", size=8.4)

    row_label(y_disp + 9, "VGA 文本")
    bar(left, t_release, y_disp, 22, light_gray, "PRESS BTNC TO START!", size=7.5)
    bar(t_release, t_wait_end, y_disp, 22, blue, "WAIT...", size=8.4)
    bar(t_wait_end, t_react, y_disp, 22, yellow, "PRESS BTNU!!!", size=7.6)
    bar(t_react, t_result_end, y_disp, 22, green, "xxx MS", size=8.4)

    row_label(y_react_level, "REACT 电平")
    waveform(y_react_level, [(t_react, t_react + 40)], high=16)

    row_label(y_react_pulse, "react_pulse")
    c.setStrokeColor(colors.black)
    c.setLineWidth(0.9)
    c.line(t0, y_react_pulse, right, y_react_pulse)
    pulse_marker(t_react, y_react_pulse)

    row_label(y_timer, "计时器")
    c.setStrokeColor(colors.black)
    c.setLineWidth(0.9)
    c.line(left, y_timer, right + 16, y_timer)
    c.line(right + 16, y_timer, right + 9, y_timer + 4)
    c.line(right + 16, y_timer, right + 9, y_timer - 4)
    label(right + 25, y_timer - 4, "time", size=8.5, align="left")

    dashed_event(t_wait_end, y_state + 32, ["等待到期", "timer_clr_pulse=1", "timer_value_ms=0"], color=dark)
    dashed_event(t_react, y_state + 32, ["REACT 脉冲", "采样 timer_value_ms"], color=dark)

    c.setStrokeColor(red)
    c.setLineWidth(1.2)
    c.line(t_wait_end, y_timer + 16, t_react, y_timer + 16)
    c.line(t_wait_end, y_timer + 16, t_wait_end + 7, y_timer + 20)
    c.line(t_wait_end, y_timer + 16, t_wait_end + 7, y_timer + 12)
    c.line(t_react, y_timer + 16, t_react - 7, y_timer + 20)
    c.line(t_react, y_timer + 16, t_react - 7, y_timer + 12)
    label((t_wait_end + t_react) / 2, y_timer + 25, "反应时间 = 100..5000 ms", size=9.5, align="center", color=red)

    label(
        left,
        24,
        "注：若提示前 REACT、timer_value_ms < 100 或 > 5000，则 RTL 进入 S_SHOW_RESULT 但显示 DM_FAIL；本图只画有效成绩路径。",
        size=8.8,
        align="left",
        color=gray,
    )

    c.showPage()
    c.save()
    print(OUT)


if __name__ == "__main__":
    main()
