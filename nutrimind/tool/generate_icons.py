from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
BRAND = ROOT / 'docs' / 'branding'

DEEP = (8, 47, 42)
DEEP_2 = (15, 118, 110)
MINT = (111, 227, 200)
CREAM = (247, 241, 227)


def gradient(size: int, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    column = Image.new('RGB', (1, size))
    pixels = column.load()
    for y in range(size):
        t = y / max(1, size - 1)
        pixels[0, y] = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
    return column.resize((size, size), Image.Resampling.BILINEAR)


def glow(size: int) -> Image.Image:
    small = 256
    mask = Image.new('L', (small, small), 0)
    px = mask.load()
    cx, cy, radius = small * 0.26, small * 0.18, small * 0.78
    for y in range(small):
        for x in range(small):
            d = math.hypot(x - cx, y - cy) / radius
            px[x, y] = max(0, min(255, int(150 * (1 - d) ** 2)))
    mask = mask.resize((size, size), Image.Resampling.BICUBIC)
    layer = Image.new('RGBA', (size, size), (79, 209, 184, 0))
    layer.putalpha(mask)
    return layer


def rounded_mask(size: int, radius_ratio: float = 0.225) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=int(size * radius_ratio), fill=255
    )
    return mask


def leaf_points(cx: float, cy: float, height: float, width: float, angle: float, steps: int = 160):
    h = height / 2
    w = width / 2
    pts = []

    def cubic(p0, p1, p2, p3, t):
        mt = 1 - t
        return (
            mt ** 3 * p0[0] + 3 * mt ** 2 * t * p1[0] + 3 * mt * t ** 2 * p2[0] + t ** 3 * p3[0],
            mt ** 3 * p0[1] + 3 * mt ** 2 * t * p1[1] + 3 * mt * t ** 2 * p2[1] + t ** 3 * p3[1],
        )

    bottom = (0, h)
    top = (0, -h)
    for i in range(steps + 1):
        pts.append(cubic(bottom, (-w * 1.15, h * 0.55), (-w * 1.15, -h * 0.55), top, i / steps))
    for i in range(steps + 1):
        pts.append(cubic(top, (w * 1.15, -h * 0.55), (w * 1.15, h * 0.55), bottom, i / steps))

    rad = math.radians(angle)
    ca, sa = math.cos(rad), math.sin(rad)
    out = []
    for x, y in pts:
        out.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    return out


def ring_color(t: float) -> tuple[int, int, int, int]:
    start = (129, 238, 210)
    end = (64, 163, 149)
    return tuple(round(start[i] + (end[i] - start[i]) * t) for i in range(3)) + (255,)


def draw_ring(draw: ImageDraw.ImageDraw, cx: float, cy: float, radius: float, width: float) -> None:
    start_angle, sweep = 126.0, 286.0
    steps = 280
    for i in range(steps):
        a0 = start_angle + sweep * i / steps
        a1 = start_angle + sweep * (i + 1) / steps + 0.35
        draw.arc(
            (cx - radius, cy - radius, cx + radius, cy + radius),
            start=a0,
            end=a1,
            fill=ring_color(i / steps),
            width=int(width),
        )
    for angle in (start_angle, start_angle + sweep):
        rad = math.radians(angle)
        x = cx + radius * math.cos(rad)
        y = cy + radius * math.sin(rad)
        draw.ellipse(
            (x - width / 2, y - width / 2, x + width / 2, y + width / 2),
            fill=ring_color(0 if angle == start_angle else 1),
        )


def composition(size: int, with_background: bool, content_scale: float, rounded: bool) -> Image.Image:
    scale = 4
    big = size * scale
    if with_background:
        base = gradient(big, DEEP, DEEP_2).convert('RGBA')
        base = Image.alpha_composite(base, glow(big))
    else:
        base = Image.new('RGBA', (big, big), (0, 0, 0, 0))

    cx, cy = big * 0.5, big * 0.5
    unit = big * content_scale
    ring_r = unit * 0.50
    ring_w = unit * 0.052
    leaf_h = unit * 0.78
    leaf_w = unit * 0.44

    # Soft shadow under the leaf.
    shadow = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    shadow_leaf = leaf_points(cx + unit * 0.025, cy + unit * 0.028, leaf_h, leaf_w, -35)
    ImageDraw.Draw(shadow).polygon(shadow_leaf, fill=(0, 0, 0, 120))
    shadow = shadow.filter(ImageFilter.GaussianBlur(unit * 0.028))
    base = Image.alpha_composite(base, shadow)

    ring = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    draw_ring(ImageDraw.Draw(ring), cx, cy, ring_r, ring_w)
    base = Image.alpha_composite(base, ring)

    # Leaf with a soft vertical gradient, clipped to its own silhouette.
    leaf = leaf_points(cx, cy, leaf_h, leaf_w, -35)
    leaf_mask = Image.new('L', (big, big), 0)
    ImageDraw.Draw(leaf_mask).polygon(leaf, fill=255)
    leaf_fill = gradient(big, (250, 245, 233), (230, 218, 192)).convert('RGBA')
    leaf_fill.putalpha(leaf_mask)
    base = Image.alpha_composite(base, leaf_fill)

    # Veins, also clipped to the leaf.
    veins = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    vdraw = ImageDraw.Draw(veins)
    rad = math.radians(-35)
    ca, sa = math.cos(rad), math.sin(rad)

    def local(x: float, y: float) -> tuple[float, float]:
        return (cx + x * ca - y * sa, cy + x * sa + y * ca)

    vdraw.line(
        (local(0, leaf_h * 0.34), local(0, -leaf_h * 0.36)),
        fill=DEEP + (135,),
        width=max(2, int(unit * 0.012)),
        joint='curve',
    )
    for fy in (0.17, 0.01, -0.15):
        start = local(0, leaf_h * fy)
        end = local(leaf_w * 0.26, leaf_h * (fy - 0.10))
        mirror = local(-leaf_w * 0.26, leaf_h * (fy - 0.10))
        vdraw.line((start, end), fill=DEEP + (95,), width=max(1, int(unit * 0.0065)))
        vdraw.line((start, mirror), fill=DEEP + (95,), width=max(1, int(unit * 0.0065)))
    veins.putalpha(Image.composite(veins.getchannel('A'), Image.new('L', (big, big), 0), leaf_mask))
    base = Image.alpha_composite(base, veins)

    small = base.resize((size, size), Image.Resampling.LANCZOS)
    if with_background and rounded:
        small.putalpha(rounded_mask(size))
    return small


def save_png(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, 'PNG', optimize=True)
    print(path.relative_to(ROOT), image.size)


def main() -> None:
    BRAND.mkdir(parents=True, exist_ok=True)

    master = composition(1024, True, 0.74, True)
    save_png(master, BRAND / 'icon-1024.png')
    save_png(master.resize((512, 512), Image.Resampling.LANCZOS), BRAND / 'icon-512.png')

    # Store listing icons: full-bleed square PNG, no transparent corners.
    store = composition(1024, True, 0.74, False)
    save_png(store, BRAND / 'store-icon-1024.png')
    save_png(store.resize((512, 512), Image.Resampling.LANCZOS), BRAND / 'store-icon-512.png')

    legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
    for density, px in legacy.items():
        icon = composition(px, True, 0.74, True)
        save_png(icon, RES / f'mipmap-{density}' / 'ic_launcher.png')
        round_icon = composition(px, True, 0.74, False)
        mask = Image.new('L', (px, px), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, px - 1, px - 1), fill=255)
        round_icon.putalpha(mask)
        save_png(round_icon, RES / f'mipmap-{density}' / 'ic_launcher_round.png')

    foreground = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
    for density, px in foreground.items():
        fg = composition(px, False, 0.62, False)
        save_png(fg, RES / f'mipmap-{density}' / 'ic_launcher_foreground.png')

    splash = {'mdpi': 120, 'hdpi': 180, 'xhdpi': 240, 'xxhdpi': 360, 'xxxhdpi': 480}
    for density, px in splash.items():
        save_png(composition(px, False, 0.80, False), RES / f'drawable-{density}' / 'splash_logo.png')


if __name__ == '__main__':
    main()
