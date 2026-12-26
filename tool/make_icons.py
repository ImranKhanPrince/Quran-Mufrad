#!/usr/bin/env python3
"""Draw the app icon and write every size Android and the web need.

  python3 tool/make_icons.py

The icon is the idea of the app in one picture: a word (the letter meem, for
mufradat) with the three marks under it: root, family, meaning. Colours are
the light theme's (lib/ui/theme/app_colors.dart). Needs Pillow.

Writes
  android/app/src/main/res/mipmap-*/ic_launcher.png             legacy icon
  android/app/src/main/res/mipmap-*/ic_launcher_foreground.png  adaptive layer
  android/app/src/main/res/mipmap-*/ic_launcher_monochrome.png  themed icons
  web/icons/Icon-192.png, Icon-512.png, Icon-maskable-*.png, web/favicon.png
The adaptive icon itself is mipmap-anydpi-v26/ic_launcher.xml, kept by hand.
"""
import pathlib

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"
WEB = ROOT / "web"
FONT = ROOT / "assets" / "fonts" / "AmiriQuran-Regular.ttf"

PAPER = (0xFA, 0xF7, 0xF0, 255)
INK = (0x1F, 0x1B, 0x15, 255)
MARKS = [(0xBF, 0x5B, 0x0B, 255), (0x5D, 0x58, 0xC9, 255), (0x0E, 0x84, 0x68, 255)]
LETTER = "\u0645"  # meem, in its free-standing shape

# Everything is drawn on a square of side 1.0 and scaled. The motif (letter and
# marks) fills MOTIF of the side; an adaptive layer shows only its middle 61%,
# so there the motif is drawn smaller.
SS = 4  # supersampling


def motif(size, scale, ink=INK, marks=MARKS):
    """The letter with the three marks under it, on a transparent square."""
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    font = ImageFont.truetype(str(FONT), int(s * 0.62 * scale))
    left, top, right, bottom = d.textbbox((0, 0), LETTER, font=font)
    w, h = right - left, bottom - top

    bar_w, bar_h, gap = s * 0.115 * scale, s * 0.034 * scale, s * 0.045 * scale
    row_w = 3 * bar_w + 2 * gap
    space = s * 0.075 * scale  # between letter and marks
    total_h = h + space + bar_h

    x = (s - w) / 2 - left
    y = (s - total_h) / 2 - top
    d.text((x, y), LETTER, font=font, fill=ink)

    bx = (s - row_w) / 2
    by = (s - total_h) / 2 + h + space
    for i, colour in enumerate(marks):
        x0 = bx + i * (bar_w + gap)
        d.rounded_rectangle((x0, by, x0 + bar_w, by + bar_h), radius=bar_h / 2, fill=colour)
    return img.resize((size, size), Image.LANCZOS)


def full(size, radius=0.0, scale=1.0):
    """The motif on paper, with rounded corners if radius > 0 (share of the side)."""
    s = size * SS
    base = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(base).rounded_rectangle((0, 0, s - 1, s - 1), radius=s * radius, fill=PAPER)
    base = base.resize((size, size), Image.LANCZOS)
    base.alpha_composite(motif(size, scale))
    return base


def save(img, path, flatten=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    if flatten:
        flat = Image.new("RGB", img.size, PAPER[:3])
        flat.paste(img, mask=img.split()[3])
        img = flat
    img.save(path, optimize=True)
    print(path.relative_to(ROOT), img.size[0])


def main():
    # Android: legacy icons are 48dp, adaptive layers 108dp.
    for name, factor in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
        folder = RES / f"mipmap-{name}"
        save(full(int(48 * factor), radius=0.22), folder / "ic_launcher.png")
        layer = int(108 * factor)
        save(motif(layer, 0.60), folder / "ic_launcher_foreground.png")
        white = (255, 255, 255, 255)
        save(motif(layer, 0.60, ink=white, marks=[white] * 3), folder / "ic_launcher_monochrome.png")

    # Web: plain icons, and maskable ones whose motif stays inside the safe circle.
    for size in (192, 512):
        save(full(size, radius=0.22), WEB / "icons" / f"Icon-{size}.png")
        save(full(size, scale=0.72), WEB / "icons" / f"Icon-maskable-{size}.png", flatten=True)
    save(full(48, radius=0.22), WEB / "favicon.png")

    # A large copy to look at.
    save(full(1024, radius=0.22), ROOT / "docs" / "design" / "app-icon.png")


if __name__ == "__main__":
    main()
