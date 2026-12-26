#!/usr/bin/env python3
"""Cut the app icon in every size Android and the web need from the logo.

  python3 tool/make_icons.py

The logo is docs/design/logo-source.png: a green tile with rounded corners on
black, holding the motif (arch, the word, the open book) in gold and cream.
Nothing is redrawn: every icon is that picture, cut out or continued to the
edge. Needs Pillow and NumPy.

Three shapes are made from it:
  cut-out     the tile alone, its corners transparent
  full bleed  a square with no corners, for icons the system cuts to its own
              shape (Android adaptive icons, maskable web icons). The tile's
              green is continued outwards to the edge of the square, and the
              motif is sized to stay inside the circle that is never cut off.
  silhouette  the gold and cream parts alone, in white, for themed icons

Writes
  android/app/src/main/res/mipmap-*/ic_launcher.png             legacy icon
  android/app/src/main/res/mipmap-*/ic_launcher_foreground.png  adaptive layer
  android/app/src/main/res/mipmap-*/ic_launcher_monochrome.png  themed icons
  web/icons/Icon-192.png, Icon-512.png, Icon-maskable-*.png, web/favicon.png
  docs/design/app-icon.png                                      the cut-out, for the README
The adaptive icon itself is mipmap-anydpi-v26/ic_launcher.xml, kept by hand;
the colour behind its layer is ic_launcher_background in values/colors.xml.
"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"
WEB = ROOT / "web"
SOURCE = ROOT / "docs" / "design" / "logo-source.png"

BLACK = 14  # a channel at or under this is the black around the tile
WARM = (70, 150)  # red channel: under the first is green, over the second is motif
RIM = 12  # the tile's light rim, in source pixels; left out of the full bleed
MARGIN = 1.03  # the motif's circle is drawn this much inside the safe circle
SOFTEN = 9  # blur of the continued green, in pixels of the quarter-size picture

# Share of an icon's side that is never cut off, as the diameter of a circle in
# the middle: 66 of 108 dp for an Android adaptive layer, 80% for a maskable
# web icon.
SAFE_ADAPTIVE = 66 / 108
SAFE_MASKABLE = 0.80


class Logo:
    def __init__(self, path):
        self.rgb = Image.open(path).convert("RGB")
        w, h = self.rgb.size
        pixels = np.asarray(self.rgb).astype(np.float32)

        # The tile is everything the black around it does not reach.
        # (A copy: an image made from an array is read-only, and floodfill then
        # does nothing without saying so.)
        dark = Image.fromarray(((pixels.max(axis=2) <= BLACK) * 255).astype(np.uint8)).copy()
        ImageDraw.floodfill(dark, (0, 0), 128)
        outside = np.asarray(dark) == 128
        assert outside[0, w - 1] and outside[h - 1, 0] and outside[h - 1, w - 1], "tile touches a corner"
        self.tile = Image.fromarray((~outside * 255).astype(np.uint8))
        self.box = self.tile.getbbox()

        # The motif is what is gold or cream: the green has next to no red.
        lo, hi = WARM
        warm = np.clip((pixels[:, :, 0] - lo) / (hi - lo), 0, 1) * ~outside
        self.warm = Image.fromarray((warm * 255).astype(np.uint8))
        self.centre, self.radius = enclosing_circle(warm > 0.5)

    def cutout(self, size):
        """The tile alone on a transparent square."""
        # Two pixels in from the edge, where the source is blended with black.
        mask = self.tile.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(0.7))
        tile = self.rgb.convert("RGBA")
        tile.putalpha(mask)
        tile = tile.crop(self.box)
        side = max(tile.size)
        square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        square.paste(tile, ((side - tile.width) // 2, (side - tile.height) // 2))
        return square.resize((size, size), Image.LANCZOS)

    def _place(self, image, side, fill):
        """`image` on a square of `side` source pixels, the motif's circle in the middle."""
        cx, cy = self.centre
        canvas = Image.new(image.mode, (side, side), fill)
        canvas.paste(image, (round(side / 2 - cx), round(side / 2 - cy)))
        return canvas

    def _side(self, safe):
        return int(round(2 * self.radius * MARGIN / safe))

    def full_bleed(self, size, safe):
        """A square filled to its edge, the motif inside the middle `safe` of it."""
        side = self._side(safe)
        inner = self.tile.filter(ImageFilter.MinFilter(2 * RIM + 1))
        picture = self._place(self.rgb, side, (0, 0, 0))
        known = self._place(inner, side, 0)

        # Continue the tile's colours outwards at a quarter of the size (they
        # are smooth out there), then put the sharp tile back over the middle.
        small = max(64, side // 4)
        inside = np.asarray(known.resize((small, small), Image.BOX)) == 255
        grown = grow(np.asarray(picture.resize((small, small), Image.BOX)).astype(np.float32), inside)
        # Soften what was added, without letting the tile's own colours in.
        outside = (~inside).astype(np.float32)
        soft = blur(grown * outside[:, :, None], SOFTEN) / np.maximum(blur(outside, SOFTEN), 1e-6)[:, :, None]
        grown[~inside] = soft[~inside]
        ground = Image.fromarray(np.clip(grown.round(), 0, 255).astype(np.uint8))
        ground = ground.resize((side, side), Image.BICUBIC)
        ground.paste(picture, mask=known.filter(ImageFilter.GaussianBlur(RIM / 3)))
        return ground.resize((size, size), Image.LANCZOS)

    def silhouette(self, size, safe):
        """The motif alone in white, placed as in full_bleed."""
        side = self._side(safe)
        alpha = self._place(self.warm, side, 0).resize((size, size), Image.LANCZOS)
        white = Image.new("RGBA", (size, size), (255, 255, 255, 0))
        white.putalpha(alpha)
        return white

    def edge_colour(self):
        """The green at the middle of the tile's sides, for behind the layer."""
        left, top, right, bottom = self.box
        y = (top + bottom) // 2
        r, g, b = np.asarray(self.rgb)[y - 20 : y + 20, left + 2 * RIM : left + 4 * RIM].reshape(-1, 3).mean(axis=0)
        return "#%02X%02X%02X" % (round(r), round(g), round(b))


def enclosing_circle(mask):
    """Centre and radius of a small circle around every true pixel of `mask`.

    The motif is the same left and right, so the centre is looked for on the
    vertical line through the middle of its box, on the outline points only.
    """
    ys, xs = np.nonzero(mask)
    cx = (xs.min() + xs.max()) / 2
    # The outline: the first and last motif pixel of every row and column.
    points = set()
    for y in range(ys.min(), ys.max() + 1):
        row = np.nonzero(mask[y])[0]
        if len(row):
            points.update({(row[0], y), (row[-1], y)})
    for x in range(xs.min(), xs.max() + 1):
        column = np.nonzero(mask[:, x])[0]
        if len(column):
            points.update({(x, column[0]), (x, column[-1])})
    px, py = np.array(sorted(points), dtype=np.float64).T
    best = None
    for cy in np.arange(ys.min(), ys.max() + 1, 0.5):
        radius = np.sqrt((px - cx) ** 2 + (py - cy) ** 2).max()
        if best is None or radius < best[1]:
            best = ((cx, cy), radius)
    return best


def grow(colour, known):
    """Fill the unknown pixels of `colour` from their known neighbours, ring by ring."""
    colour = colour * known[:, :, None]
    weight = known.astype(np.float32)
    while not known.all():
        total = np.zeros_like(colour)
        count = np.zeros_like(weight)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                total += shifted(colour, dy, dx)
                count += shifted(weight, dy, dx)
        ring = ~known & (count > 0)
        colour[ring] = total[ring] / count[ring][:, None]
        weight[ring] = 1
        known = known | ring
    return colour


def blur(a, sigma):
    """A Gaussian blur of a float array, along its first two axes."""
    reach = int(3 * sigma)
    kernel = np.exp(-np.arange(-reach, reach + 1) ** 2 / (2 * sigma**2))
    kernel /= kernel.sum()
    for axis in (0, 1):
        pad = [(reach, reach) if i == axis else (0, 0) for i in range(a.ndim)]
        a = np.apply_along_axis(lambda v: np.convolve(v, kernel, mode="valid"), axis, np.pad(a, pad, mode="edge"))
    return a


def shifted(a, dy, dx):
    """`a` moved by (dy, dx), with nothing coming in at the edges."""
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    out[max(dy, 0) : h + min(dy, 0), max(dx, 0) : w + min(dx, 0)] = a[max(-dy, 0) : h + min(-dy, 0), max(-dx, 0) : w + min(-dx, 0)]
    return out


def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
    print(path.relative_to(ROOT), img.size[0])


def main():
    logo = Logo(SOURCE)
    print("tile", logo.box, "motif circle", logo.centre, round(logo.radius, 1), "edge", logo.edge_colour())

    # Android: legacy icons are 48dp, adaptive layers 108dp.
    for name, factor in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
        folder = RES / f"mipmap-{name}"
        save(logo.cutout(int(48 * factor)), folder / "ic_launcher.png")
        layer = int(108 * factor)
        save(logo.full_bleed(layer, SAFE_ADAPTIVE), folder / "ic_launcher_foreground.png")
        save(logo.silhouette(layer, SAFE_ADAPTIVE), folder / "ic_launcher_monochrome.png")

    # Web: the tile as it is, and maskable icons that the system cuts itself.
    for size in (192, 512):
        save(logo.cutout(size), WEB / "icons" / f"Icon-{size}.png")
        save(logo.full_bleed(size, SAFE_MASKABLE), WEB / "icons" / f"Icon-maskable-{size}.png")
    save(logo.cutout(48), WEB / "favicon.png")

    # A copy to look at, and for the README.
    save(logo.cutout(512), ROOT / "docs" / "design" / "app-icon.png")


if __name__ == "__main__":
    main()
