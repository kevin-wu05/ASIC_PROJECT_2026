from pathlib import Path

from reportlab.lib import colors
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.cidfonts import UnicodeCIDFont
from reportlab.pdfgen import canvas


OUT = Path(__file__).resolve().parents[1] / "figures" / "vga_horizontal.pdf"


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    pdfmetrics.registerFont(UnicodeCIDFont("STSong-Light"))

    width, height = 820, 420
    c = canvas.Canvas(str(OUT), pagesize=(width, height))
    c.setTitle("VGA horizontal timing")

    dark = colors.HexColor("#204870")
    blue = colors.HexColor("#eaf3fb")
    green = colors.HexColor("#e6f4ea")
    red_fill = colors.HexColor("#fdecec")
    gray_fill = colors.HexColor("#eeeeee")
    gray = colors.HexColor("#444444")
    red = colors.HexColor("#b3261e")

    left = 118
    right = 750
    total_w = right - left
    top = 318
    bar_h = 28

    def x_of(count):
        return left + total_w * count / 800.0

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

    def draw_arrow_axis(y, label):
        c.setStrokeColor(colors.black)
        c.setLineWidth(0.9)
        c.line(left, y, right + 14, y)
        c.line(right + 14, y, right + 7, y + 4)
        c.line(right + 14, y, right + 7, y - 4)
        text(right + 24, y - 4, label, size=8.8, align="left", face="Helvetica")

    def draw_bar():
        segments = [
            (0, 640, green, "Active video", "0..639", "640"),
            (640, 656, gray_fill, "Front porch", "640..655", "16"),
            (656, 752, red_fill, "HSYNC", "656..751", "96, low"),
            (752, 800, gray_fill, "Back porch", "752..799", "48"),
        ]
        for start, end, fill, title, rng, length in segments:
            x0, x1 = x_of(start), x_of(end)
            c.setFillColor(fill)
            c.setStrokeColor(dark)
            c.setLineWidth(1.0)
            c.rect(x0, top, x1 - x0, bar_h, fill=1, stroke=1)
            label_x = (x0 + x1) / 2
            title_size = 8.5 if end - start < 32 else 9.4
            text(label_x, top + bar_h + 15, title, size=title_size, face="Helvetica")
            text(label_x, top + 10, length, size=8.7, face="Helvetica")
            if end - start >= 40:
                text(label_x, top - 14, rng, size=8.2, face="Helvetica", color=gray)

        tick_y = top - 30
        draw_arrow_axis(tick_y, "hcount")
        for count in [0, 640, 656, 752, 800]:
            x = x_of(count)
            c.setStrokeColor(colors.black)
            c.line(x, tick_y - 4, x, tick_y + 4)
            size = 8.4
            dx = 0
            if count == 640:
                dx = -10
            elif count == 656:
                dx = 10
            elif count == 752:
                dx = -6
            elif count == 800:
                dx = 6
            text(x + dx, tick_y - 18, str(count), size=size, face="Helvetica")

    def draw_dashed_boundary(count, y0, y1):
        c.setStrokeColor(dark)
        c.setDash(4, 3)
        c.setLineWidth(0.7)
        c.line(x_of(count), y0, x_of(count), y1)
        c.setDash()

    def draw_digital_wave(y, lows=None, highs=None, high_level=18):
        lows = lows or []
        highs = highs or []
        c.setStrokeColor(colors.black)
        c.setLineWidth(1.2)
        points = [(left, y)]
        if lows:
            cursor = left
            for start, end in lows:
                xs, xe = x_of(start), x_of(end)
                points.extend([(xs, y), (xs, y - high_level), (xe, y - high_level), (xe, y)])
                cursor = xe
            points.append((right, y))
        elif highs:
            cursor = left
            for start, end in highs:
                xs, xe = x_of(start), x_of(end)
                points.extend([(xs, y), (xs, y + high_level), (xe, y + high_level), (xe, y)])
                cursor = xe
            points.append((right, y))
        else:
            points.append((right, y))
        path = c.beginPath()
        path.moveTo(points[0][0], points[0][1])
        for x, yy in points[1:]:
            path.lineTo(x, yy)
        c.drawPath(path)

    def draw_level_wave(y, high_ranges, high_level=18):
        c.setStrokeColor(colors.black)
        c.setLineWidth(1.2)
        points = []
        cursor = left
        for start, end in high_ranges:
            xs, xe = x_of(start), x_of(end)
            if not points:
                points.append((left, y + high_level if start == 0 else y))
            if xs > cursor:
                points.extend([(xs, y), (xs, y + high_level)])
            else:
                points.append((xs, y + high_level))
            points.extend([(xe, y + high_level), (xe, y)])
            cursor = xe
        points.append((right, y))
        path = c.beginPath()
        path.moveTo(points[0][0], points[0][1])
        for x, yy in points[1:]:
            path.lineTo(x, yy)
        c.drawPath(path)

    c.setFillColor(colors.white)
    c.rect(0, 0, width, height, fill=1, stroke=0)

    text(width / 2, 392, "VGA 水平方向 RTL 时序关系", size=13)
    text(
        width / 2,
        374,
        "参数区间为 640 + 16 + 96 + 48 = 800；hsync 低有效；端口输出由 pixel_stb 推进",
        size=9.2,
        color=gray,
    )

    draw_bar()

    for boundary in [640, 656, 752, 800]:
        draw_dashed_boundary(boundary, 92, top + bar_h + 4)

    row_label(214, "h_active(raw)")
    draw_level_wave(214, high_ranges=[(0, 640)])
    text((x_of(0) + x_of(640)) / 2, 238, "可见区为高", size=8.8, color=dark)
    text((x_of(640) + x_of(800)) / 2, 204, "blanking", size=8.4, color=gray, face="Helvetica")

    row_label(166, "hsync(raw)")
    draw_digital_wave(166, lows=[(656, 752)])
    text((x_of(656) + x_of(752)) / 2, 139, "低有效同步脉冲", size=8.8, color=red)

    row_label(118, "vga_hs(pin)")
    draw_digital_wave(118, lows=[(657, 753)])
    text((x_of(657) + x_of(753)) / 2, 91, "raw 同步再打一拍后到管脚", size=8.4, color=gray)

    row_label(70, "pixel_stb")
    c.setStrokeColor(colors.black)
    c.setLineWidth(1.0)
    c.line(left, 70, right, 70)
    # Draw representative clock-enable pulses, not every one of the 800 pulses.
    for count in [0, 1, 2, 638, 639, 640, 655, 656, 751, 752, 799]:
        x = x_of(count)
        c.setStrokeColor(dark)
        c.setLineWidth(0.8)
        c.line(x, 70, x, 82)
        c.line(x, 82, x + 5, 82)
        c.line(x + 5, 82, x + 5, 70)
    text(left + 118, 48, "示意：每个 pixel_stb 推进一个 hcount", size=8.6, color=gray)

    text(
        left,
        27,
        "注：vga_timing 在同一时钟块内用旧 hcnt 计算 raw 同步/active，testbench 按一拍寄存相位检查；",
        size=8.2,
        align="left",
        color=gray,
    )
    text(
        left,
        12,
        "basys3_top 又将 raw 同步和 RGB 一起打一拍输出到 VGA 管脚。图中 pin 行的一拍偏移为示意，真实偏移为一个 pixel_stb 采样周期。",
        size=8.2,
        align="left",
        color=gray,
    )

    c.showPage()
    c.save()
    print(OUT)


if __name__ == "__main__":
    main()
