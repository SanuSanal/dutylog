"""Frames phone screenshots for the Play Store, at 1080 x 1920.

Run from the repository root: python store/make_screenshots.py FOLDER
FOLDER holds 1080 x 2400 screenshots named as in SHOTS. Use a profile build
with sample names, so that there is no debug ribbon and no real person.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

NAVY, GOLD, CORAL, BLUE, SAGE = "#27306B", "#FFC857", "#F2896B", "#9AD0F0", "#DDE7CF"
SHOTS = [
    ("morning", "Know your\nnext shift", NAVY, "#FFFFFF"),
    ("calendar", "See the whole month\nat a glance", GOLD, "#3A2800"),
    ("widget", "Today’s duty on\nyour home screen", CORAL, "#3B1006"),
    ("night", "A different sky\nfor every shift", BLUE, "#08324D"),
    ("edit", "Change a day\nin seconds", SAGE, "#26351F"),
    ("rosters", "Share a roster\nwith a view-only link", NAVY, "#FFFFFF"),
    ("calendar-dark", "Easy on the eyes\nafter dark", GOLD, "#3A2800"),
]
W, H = 1080, 1920
SCREEN_W, SCREEN_H, TOP, BEZEL = 680, 1511, 336, 14
OUT = Path("store/screenshots")


def rounded(size, radius):
    big = Image.new("L", (size[0] * 4, size[1] * 4), 0)
    ImageDraw.Draw(big).rounded_rectangle(
        (0, 0, big.width - 1, big.height - 1), radius * 4, fill=255)
    return big.resize(size, Image.Resampling.LANCZOS)


def main(folder):
    OUT.mkdir(exist_ok=True)
    font = ImageFont.truetype("assets/fonts/Acme-Regular.ttf", 92)
    for number, (name, text, color, on_color) in enumerate(SHOTS, 1):
        image = Image.new("RGB", (W, H), color)
        ImageDraw.Draw(image).multiline_text(
            (W / 2, 176), text, font=font, fill=on_color, anchor="mm",
            align="center", spacing=14)

        x = (W - SCREEN_W) // 2
        body = (SCREEN_W + 2 * BEZEL, SCREEN_H + 2 * BEZEL)
        shadow = Image.new("L", (W, H), 0)
        shadow.paste(70, (x - BEZEL, TOP - BEZEL + 18), rounded(body, 66))
        image.paste("#000000", (0, 0), shadow.filter(ImageFilter.GaussianBlur(24)))
        image.paste("#14161F", (x - BEZEL, TOP - BEZEL), rounded(body, 66))
        screen = Image.open(Path(folder) / f"{name}.png").convert("RGB")
        screen = screen.resize((SCREEN_W, SCREEN_H), Image.Resampling.LANCZOS)
        image.paste(screen, (x, TOP), rounded(screen.size, 52))
        image.save(OUT / f"{number}-{name}.png", optimize=True)


main(sys.argv[1])
