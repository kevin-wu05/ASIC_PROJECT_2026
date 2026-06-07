from pathlib import Path

from reportlab.lib import colors
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.cidfonts import UnicodeCIDFont
from reportlab.pdfgen import canvas


OUT = Path(__file__).resolve().parents[1] / "figures" / "vga_vertical.pdf"


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    pdfmetrics.registerFont(UnicodeCIDFont("STSong-Light"))

    width, height = 820, 420
    c = canvas.Canvas(str(OUT), pagesize=(width, height))
    c.setTitle("VGA vertical timing")

    dark = colors.HexColor("#204870")
    green = colors.HexColor("#e6f4ea")
    red_fill = colors.HexColor("#fdecec")
    gray_fill = colors.HexColor("#eeeeee")
    gray = colors.HexColor("#444444")
    red = colors.HexColor("#b3261e")

    left = 118
    right = 750
    top = 318
    bar_h = 28

    # Schematic layout, not strict proportional scaling.
    # The narrow blanking regions are deliberately expanded for readability.
    layout_points = [
        (0, left),
        (480, 550),
        (490, 635),
        (492, 692),
        (525, right),
    ]

    def x_of(count):
        if count <= layout_points[0][0]:
            return layout_points[0][1]
        for (c0, x0), (c1, x1) in zip(layout_points, layout_points[1:]):
            if count <= c1:
                if c1 == c0:
                    return x1
                t = (count - c0) / float(c1 - c0)
                return x0 + (x1 - x0) * t
        return layout_points[-1][1]

    def font(size, face="STSong-Light"):
        c.setFont(face, size)

    def text(x, y, value, size=9.5, align="center", color=colors.black, face="STSong-Light"):
        c.setFillColor(color)
        font(size, face)
        if align == "center":
            c.drawCentredString(x, y, value)
        elif align == "right":
            c.drawRightString(x, y, value)
        else:
            c.drawString(x, y, value)

    def row_label(y, value):
        text(left - 18, y - 4, value, size=10, align="right")

    def draw_axis(y, label):
        c.setStrokeColor(colors.black)
        c.setLineWidth(0.9)
        c.line(left, y, right + 14, y)
        c.line(right + 14, y, right + 7, y + 4)
        c.line(right + 14, y, right + 7, y - 4)
        text(right + 24, y - 4, label, size=8.8, align="left", face="Helvetica")

    def draw_bar():
        title_y = top + bar_h + 13
        segments = [
            (0, 480, green, "Active video", "0..479", "480"),
            (480, 490, gray_fill, "FP", "480..489", "10"),
            (490, 492, red_fill, "VSYNC", "490..491", "2, low"),
            (492, 525, gray_fill, "BP", "492..524", "33"),
        ]

        for start, end, fill, title, rng, length in segments:
            x0, x1 = x_of(start), x_of(end)
            c.setFillColor(fill)
            c.setStrokeColor(dark)
            c.setLineWidth(1.0)
            c.rect(x0, top, x1 - x0, bar_h, fill=1, stroke=1)

            if title == "Active video":
                text((x0 + x1) / 2, title_y, title, size=9.2, face="Helvetica")
            elif title == "FP":
                text(x0 + 12, title_y, title, size=8.2, align="left", face="Helvetica")
            elif title == "VSYNC":
                text((x0 + x1) / 2, title_y, title, size=7.9, face="Helvetica")
            else:
                text(x1 - 12, title_y, title, size=8.2, align="right", face="Helvetica")

            text((x0 + x1) / 2, top + 10, length, size=8.7, face="Helvetica")
            text((x0 + x1) / 2, top - 14, rng, size=8.2, face="Helvetica", color=gray)

        tick_y = top - 30
        draw_axis(tick_y, "vcount")
        tick_specs = [
            (0, 0),
            (480, -10),
            (490, 8),
            (492, -6),
            (525, 6),
        ]
        for count, dx in tick_specs:
            x = x_of(count)
            c.setStrokeColor(colors.black)
            c.line(x, tick_y - 4, x, tick_y + 4)
            text(x + dx, tick_y - 18, str(count), size=8.2, face="Helvetica")

    def draw_dashed_boundary(count, y0, y1):
        c.setStrokeColor(dark)
        c.setDash(4, 3)
        c.setLineWidth(0.7)
        c.line(x_of(count), y0, x_of(count), y1)
        c.setDash()

    def draw_level_wave(y, start, end, high_level=18):
        xs, xe = x_of(start), x_of(end)
        c.setStrokeColor(colors.black)
        c.setLineWidth(1.2)
        path = c.beginPath()
        path.moveTo(left, y)
        if xs > left:
            path.lineTo(xs, y)
        path.lineTo(xs, y + high_level)
        path.lineTo(xe, y + high_level)
        path.lineTo(xe, y)
        path.lineTo(right, y)
        c.drawPath(path)

    def draw_low_pulse(y, start, end, high_level=18):
        xs, xe = x_of(start), x_of(end)
        c.setStrokeColor(colors.black)
        c.setLineWidth(1.2)
        path = c.beginPath()
        path.moveTo(left, y)
        if xs > left:
            path.lineTo(xs, y)
        path.lineTo(xs, y - high_level)
        path.lineTo(xe, y - high_level)
        path.lineTo(xe, y)
        path.lineTo(right, y)
        c.drawPath(path)

    c.setFillColor(colors.white)
    c.rect(0, 0, width, height, fill=1, stroke=0)

    text(width / 2, 392, "VGA 垂直方向 RTL 时序关系", size=13)
    text(
        width / 2,
        374,
        "参数区间为 480 + 10 + 2 + 33 = 525；vsync 低有效；FP/BP 分别表示前/后肩；"
        "图按语义展开，不按严格比例，重点是 RTL 关系而不是几何缩放。",
        size=8.9,
        color=gray,
    )

    draw_bar()

    for boundary in [480, 490, 492, 525]:
        draw_dashed_boundary(boundary, 92, top + bar_h + 4)

    row_label(214, "v_active(raw)")
    draw_level_wave(214, 0, 480)
    text((x_of(0) + x_of(480)) / 2, 238, "可见区为高", size=8.8, color=dark)
    text((x_of(480) + x_of(525)) / 2, 204, "blanking", size=8.4, color=gray, face="Helvetica")

    row_label(166, "vsync(raw)")
    draw_low_pulse(166, 490, 492)
    text((x_of(490) + x_of(492)) / 2, 139, "低有效同步脉冲", size=8.8, color=red)

    row_label(118, "vga_vs(pin)")
    draw_low_pulse(118, 491, 493)
    text((x_of(491) + x_of(493)) / 2, 91, "raw 同步再打一拍后到管脚", size=8.3, color=gray)

    text(left + 86, 58, "每当 hcnt 到 799 且 pixel_stb 有效时，vcnt 才加 1", size=8.6, color=gray, align="left")

    text(
        left,
        27,
        "注：vga_timing 在同一时钟块内用旧 vcnt 计算 raw 同步/active；vcount 只在行尾更新。",
        size=8.2,
        align="left",
        color=gray,
    )
    text(
        left,
        12,
        "basys3_top 再将 raw 同步和 RGB 一起打一拍输出到 VGA 管脚。图中 pin 行的延迟为示意，"
        "实际对应一个 pixel_stb 采样周期。",
        size=8.2,
        align="left",
        color=gray,
    )

    c.showPage()
    c.save()
    print(OUT)


if __name__ == "__main__":
    main()
