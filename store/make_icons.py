"""Draws the DutyLog icon in every size the app and the Play Store need.

Run from the repository root: python store/make_icons.py (needs Pillow).
Then run: dart run flutter_native_splash:create
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

NAVY, GOLD, CORAL, BLUE = "#27306B", "#FFC857", "#F2896B", "#9AD0F0"
# Three shifts, each starting before the last one ends: x, y, colour on a
# 256 x 256 canvas.
BAR_W, BAR_H = 92, 38
BARS = [(46, 59, GOLD), (82, 109, CORAL), (118, 159, BLUE)]
TAGLINE = "Know your next shift"
RES = Path("android/app/src/main/res")
SS = 4  # drawn larger, then scaled down for smooth edges


def draw_mark(image, scale, cx, cy):
    """Draws the mark centred on cx, cy, with 256 units = 256 * scale pixels."""
    draw = ImageDraw.Draw(image)
    for x, y, color in BARS:
        left, top = cx + (x - 128) * scale, cy + (y - 128) * scale
        draw.rounded_rectangle(
            (left, top, left + BAR_W * scale - 1, top + BAR_H * scale - 1),
            radius=BAR_H * scale / 2, fill=color)


def tile(size, radius):
    big = size * SS
    image = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(image).rounded_rectangle(
        (0, 0, big - 1, big - 1), radius=radius * big, fill=NAVY)
    draw_mark(image, big / 256, big / 2, big / 2)
    return image.resize((size, size), Image.Resampling.LANCZOS)


def vector(colors, scale=0.3):
    """The mark on Android's 108dp canvas, inside the 66dp every shape shows."""
    paths = ""
    for (x, y, _), color in zip(BARS, colors):
        r = BAR_H / 2
        d = (f"M{x + r:g},{y}h{BAR_W - BAR_H}a{r:g},{r:g} 0,0 1,0 {BAR_H}"
             f"h-{BAR_W - BAR_H}a{r:g},{r:g} 0,0 1,0 -{BAR_H}z")
        paths += (f'        <path android:fillColor="{color}"\n'
                  f'            android:pathData="{d}" />\n')
    offset = 54 - 128 * scale
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Made by store/make_icons.py -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group android:scaleX="{scale}" android:scaleY="{scale}"
        android:translateX="{offset:g}" android:translateY="{offset:g}">
{paths}    </group>
</vector>
"""


def font(size):
    return ImageFont.truetype("assets/fonts/Acme-Regular.ttf", size * SS)


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def main():
    write(RES / "drawable/ic_launcher_foreground.xml",
          vector([color for *_, color in BARS]))
    write(RES / "drawable/ic_launcher_monochrome.xml", vector(["#000000"] * 3))
    write(RES / "values/ic_launcher_background.xml",
          f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">{NAVY}</color>
</resources>
""")
    write(RES / "mipmap-anydpi-v26/ic_launcher.xml",
          """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
""")
    # Android 7 has no adaptive icons.
    for density, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                          ("xxhdpi", 144), ("xxxhdpi", 192)):
        tile(size, 0.22).save(RES / f"mipmap-{density}/ic_launcher.png")

    splash = Image.new("RGBA", (768 * SS, 768 * SS), (0, 0, 0, 0))
    draw_mark(splash, 3 * SS, 384 * SS, 384 * SS)
    splash.resize((768, 768), Image.Resampling.LANCZOS).save("store/splash.png")

    # Android 12 and later shows this below the icon, at 200 x 80 dp.
    tagline = Image.new("RGBA", (800 * SS, 320 * SS), (0, 0, 0, 0))
    ImageDraw.Draw(tagline).text((400 * SS, 160 * SS), TAGLINE, font=font(84),
                                 fill=GOLD, anchor="mm")
    tagline.resize((800, 320), Image.Resampling.LANCZOS).save(
        "store/splash-tagline.png")

    # Google Play rounds the corners itself.
    tile(512, 0).convert("RGB").save("store/play-icon-512.png")
    tile(512, 0.22).save("store/logo.png")

    banner = Image.new("RGB", (1024 * SS, 500 * SS), NAVY)
    draw_mark(banner, 1.55 * SS, 265 * SS, 250 * SS)
    draw = ImageDraw.Draw(banner)
    draw.text((470 * SS, 222 * SS), "DutyLog", font=font(124), fill="white",
              anchor="lm")
    draw.text((474 * SS, 332 * SS), TAGLINE, font=font(48),
              fill=GOLD, anchor="lm")
    banner.resize((1024, 500), Image.Resampling.LANCZOS).save("store/play-banner-1024x500.png")


main()
