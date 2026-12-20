from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
BRAND = ROOT / 'docs' / 'branding'

# Brand palette
DEEP = (5, 32, 29)
TEAL = (16, 110, 99)
BRIGHT_TEAL = (21, 133, 118)
MINT_LIGHT = (166, 249, 222)
MINT_MID = (112, 234, 198)
MINT_DEEP = (70, 188, 162)
CREAM_LIGHT = (255, 253, 247)
CREAM_MID = (246, 238, 222)
CREAM_SHADE = (226, 211, 184)
INK = (7, 39, 35)
INK_LIGHT = (22, 74, 66)

RING_START = 128.0
RING_SWEEP = 284.0
PLATE_RADIUS = 0.335
CUTLERY_TILT = -9.0


def stops_color(stops: list[tuple[float, tuple[int, int, int]]], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        if t <= p1:
            f = (t - p0) / max(1e-6, p1 - p0)
            return tuple(round(c0[j] + (c1[j] - c0[j]) * f) for j in range(3))
    return stops[-1][1]


def gradient(size: int, stops: list[tuple[float, tuple[int, int, int]]], diagonal: bool = True) -> Image.Image:
    n = 256
    img = Image.new('RGB', (n, n))
    px = img.load()
    for y in range(n):
        for x in range(n):
            t = (x + y) / (2 * (n - 1)) if diagonal else y / (n - 1)
            px[x, y] = stops_color(stops, t)
    return img.resize((size, size), Image.Resampling.BICUBIC)


def radial(size: int, cx: float, cy: float, radius: float, color: tuple[int, int, int],
           alpha: int, power: float = 2.0, invert: bool = False) -> Image.Image:
    n = 256
    mask = Image.new('L', (n, n), 0)
    px = mask.load()
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - cx * n, y - cy * n) / (radius * n)
            v = d ** power if invert else (1 - d) ** power
            px[x, y] = max(0, min(alpha, int(alpha * v)))
    layer = Image.new('RGBA', (size, size), color + (0,))
    layer.putalpha(mask.resize((size, size), Image.Resampling.BICUBIC))
    return layer


def circle_mask(size: int, cx: float, cy: float, radius: float) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).ellipse(
        (cx - radius, cy - radius, cx + radius, cy + radius), fill=255
    )
    return mask


def annulus_mask(size: int, cx: float, cy: float, outer: float, inner: float) -> Image.Image:
    mask = circle_mask(size, cx, cy, outer)
    ImageDraw.Draw(mask).ellipse(
        (cx - inner, cy - inner, cx + inner, cy + inner), fill=0
    )
    return mask


def arc_mask(size: int, cx: float, cy: float, radius: float, width: float,
             start: float, sweep: float, cap: bool = True) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    draw = ImageDraw.Draw(mask)
    draw.arc(
        (cx - radius, cy - radius, cx + radius, cy + radius),
        start=start, end=start + sweep, fill=255, width=max(1, int(width)),
    )
    if cap:
        for angle in (start, start + sweep):
            rad = math.radians(angle)
            x = cx + radius * math.cos(rad)
            y = cy + radius * math.sin(rad)
            draw.ellipse(
                (x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=255
            )
    return mask


def colorize(size: int, stops: list[tuple[float, tuple[int, int, int]]],
             mask: Image.Image, alpha: int = 255, diagonal: bool = True) -> Image.Image:
    layer = gradient(size, stops, diagonal).convert('RGBA')
    layer.putalpha(mask.point(lambda v: v * alpha // 255))
    return layer


def flat(size: int, color: tuple[int, int, int], mask: Image.Image, alpha: int = 255) -> Image.Image:
    layer = Image.new('RGBA', (size, size), color + (0,))
    layer.putalpha(mask.point(lambda v: v * alpha // 255))
    return layer


def cubic(p0, p1, p2, p3, t: float) -> tuple[float, float]:
    mt = 1 - t
    return (
        mt ** 3 * p0[0] + 3 * mt ** 2 * t * p1[0] + 3 * mt * t ** 2 * p2[0] + t ** 3 * p3[0],
        mt ** 3 * p0[1] + 3 * mt ** 2 * t * p1[1] + 3 * mt * t ** 2 * p2[1] + t ** 3 * p3[1],
    )


def draw_cutlery(size: int, cx: float, cy: float, unit: float) -> Image.Image:
    """A fork and a knife drawn as smooth filled shapes, then tilted as one mark."""
    layer = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    u = unit
    fx = cx - u * 0.094
    kx = cx + u * 0.094

    # Fork: four gently curved tines, a shoulder and a tapered handle.
    for offset in (-0.032, -0.011, 0.011, 0.032):
        x = fx + u * offset
        tines = [
            cubic((x, cy + u * 0.035), (x - u * 0.002, cy - u * 0.06),
                  (x - u * 0.002, cy - u * 0.14), (x, cy - u * 0.195), i / 32)
            for i in range(33)
        ]
        tines += [
            cubic((x, cy - u * 0.195), (x + u * 0.002, cy - u * 0.14),
                  (x + u * 0.002, cy - u * 0.06), (x, cy + u * 0.035), i / 32)
            for i in range(33)
        ]
        draw.line(tines, fill=INK + (255,), width=max(3, int(u * 0.0090)), joint='curve')
    draw.rounded_rectangle(
        (fx - u * 0.043, cy + u * 0.020, fx + u * 0.043, cy + u * 0.058),
        radius=u * 0.015, fill=INK + (255,),
    )
    draw.polygon(
        [
            (fx - u * 0.014, cy + u * 0.045),
            (fx + u * 0.014, cy + u * 0.045),
            (fx + u * 0.018, cy + u * 0.205),
            (fx - u * 0.018, cy + u * 0.205),
        ],
        fill=INK + (255,),
    )
    draw.ellipse(
        (fx - u * 0.018, cy + u * 0.195, fx + u * 0.018, cy + u * 0.215),
        fill=INK + (255,),
    )

    # Knife: a tapered blade with a curved spine and a matching handle.
    left = [
        cubic((kx - u * 0.004, cy - u * 0.200), (kx - u * 0.020, cy - u * 0.13),
              (kx - u * 0.024, cy - u * 0.05), (kx - u * 0.024, cy + u * 0.025), i / 40)
        for i in range(41)
    ]
    right = [
        cubic((kx + u * 0.024, cy + u * 0.025), (kx + u * 0.020, cy - u * 0.06),
              (kx + u * 0.013, cy - u * 0.14), (kx + u * 0.004, cy - u * 0.200), i / 40)
        for i in range(41)
    ]
    draw.polygon(left + right, fill=INK + (255,))
    draw.rounded_rectangle(
        (kx - u * 0.030, cy + u * 0.012, kx + u * 0.030, cy + u * 0.045),
        radius=u * 0.010, fill=INK + (255,),
    )
    draw.polygon(
        [
            (kx - u * 0.012, cy + u * 0.038),
            (kx + u * 0.012, cy + u * 0.038),
            (kx + u * 0.016, cy + u * 0.205),
            (kx - u * 0.016, cy + u * 0.205),
        ],
        fill=INK + (255,),
    )
    draw.ellipse(
        (kx - u * 0.016, cy + u * 0.195, kx + u * 0.016, cy + u * 0.215),
        fill=INK + (255,),
    )

    # Give the whole cutlery set a subtle vertical material gradient.
    shade = gradient(size, [(0.0, INK_LIGHT), (0.55, INK), (1.0, INK)]).convert('RGBA')
    shade.putalpha(layer.getchannel('A'))
    layer = shade

    glints = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glints)
    for offset in (-0.032, -0.011, 0.011, 0.032):
        x = fx + u * offset
        gdraw.line(
            ((x - u * 0.0015, cy - u * 0.175), (x - u * 0.0022, cy - u * 0.075)),
            fill=MINT_LIGHT + (120,), width=max(1, int(u * 0.0025)),
        )
    gdraw.line(
        ((kx + u * 0.008, cy - u * 0.170), (kx + u * 0.016, cy - u * 0.010)),
        fill=MINT_LIGHT + (160,), width=max(1, int(u * 0.0045)),
    )
    gdraw.line(
        ((fx - u * 0.008, cy + u * 0.070), (fx - u * 0.010, cy + u * 0.185)),
        fill=MINT_LIGHT + (55,), width=max(1, int(u * 0.0025)),
    )
    layer = Image.alpha_composite(layer, glints)

    return layer.rotate(CUTLERY_TILT, resample=Image.Resampling.BICUBIC, center=(cx, cy))


def composition(size: int, with_background: bool, content_scale: float, rounded: bool) -> Image.Image:
    big = max(2048, min(4096, size * 4))
    unit = big * content_scale
    cx = cy = big / 2

    if with_background:
        base = gradient(big, [
            (0.0, DEEP), (0.48, TEAL), (1.0, BRIGHT_TEAL),
        ]).convert('RGBA')
        base = Image.alpha_composite(base, radial(big, 0.22, 0.14, 0.85, MINT_MID, 88))
        base = Image.alpha_composite(base, radial(big, 0.5, 0.5, 0.93, (0, 0, 0), 82, power=2.6, invert=True))
    else:
        base = Image.new('RGBA', (big, big), (0, 0, 0, 0))

    # Budget ring: a faint track, then a glowing, gradient-filled progress arc.
    ring_r = unit * 0.50
    ring_w = max(4, int(unit * 0.045))
    track = arc_mask(big, cx, cy, ring_r, int(ring_w * 0.55), 0, 360, cap=False)
    base = Image.alpha_composite(base, flat(big, MINT_DEEP, track, 26))

    progress = arc_mask(big, cx, cy, ring_r, ring_w, RING_START, RING_SWEEP)
    bloom = progress.filter(ImageFilter.GaussianBlur(unit * 0.032)).point(lambda v: int(v * 0.38))
    glow = Image.new('RGBA', (big, big), MINT_LIGHT + (0,))
    glow.putalpha(bloom)
    base = Image.alpha_composite(base, glow)
    base = Image.alpha_composite(base, colorize(big, [
        (0.0, MINT_LIGHT), (0.55, MINT_MID), (1.0, MINT_DEEP),
    ], progress))

    rad = math.radians(RING_START + RING_SWEEP)
    ex = cx + ring_r * math.cos(rad)
    ey = cy + ring_r * math.sin(rad)
    dot = circle_mask(big, ex, ey, ring_w * 0.58)
    dot_glow = dot.filter(ImageFilter.GaussianBlur(unit * 0.018)).point(lambda v: int(v * 0.55))
    dot_layer = Image.new('RGBA', (big, big), MINT_LIGHT + (0,))
    dot_layer.putalpha(dot_glow)
    base = Image.alpha_composite(base, dot_layer)
    base = Image.alpha_composite(base, flat(big, (238, 255, 247), dot, 235))

    # Frosted pool behind the plate.
    base = Image.alpha_composite(
        base, radial(big, 0.5, 0.5, unit * 0.46 / big, MINT_LIGHT, 24)
    )

    # Ceramic plate: soft shadow, body, inner well, bevel rim and a top-left highlight.
    plate_r = unit * PLATE_RADIUS
    shadow = circle_mask(big, cx, cy + unit * 0.024, plate_r).filter(
        ImageFilter.GaussianBlur(unit * 0.034)
    )
    base = Image.alpha_composite(base, flat(big, (0, 0, 0), shadow, 105))

    plate_mask = circle_mask(big, cx, cy, plate_r)
    base = Image.alpha_composite(base, colorize(big, [
        (0.0, CREAM_LIGHT), (0.55, CREAM_MID), (1.0, CREAM_SHADE),
    ], plate_mask))

    well = colorize(big, [
        (0.0, CREAM_MID), (1.0, CREAM_SHADE),
    ], circle_mask(big, cx, cy, plate_r * 0.80), alpha=72)
    base = Image.alpha_composite(base, well)

    rim = annulus_mask(big, cx, cy, plate_r * 0.985, plate_r * 0.83)
    base = Image.alpha_composite(base, colorize(big, [
        (0.0, (255, 255, 255)), (1.0, (214, 196, 166)),
    ], rim, alpha=135))

    highlight = arc_mask(
        big, cx, cy, plate_r * 0.915, plate_r * 0.030, 196, 68, cap=False,
    ).filter(ImageFilter.GaussianBlur(unit * 0.006))
    base = Image.alpha_composite(base, flat(big, (255, 255, 255), highlight, 155))

    cutlery = draw_cutlery(big, cx, cy, unit)
    cutlery.putalpha(Image.composite(
        cutlery.getchannel('A'), Image.new('L', (big, big), 0), plate_mask
    ))
    base = Image.alpha_composite(base, cutlery)

    small = base.resize((size, size), Image.Resampling.LANCZOS)
    if with_background and rounded:
        mask = Image.new('L', (size, size), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            (0, 0, size - 1, size - 1), radius=int(size * 0.245), fill=255
        )
        small.putalpha(mask)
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
        save_png(composition(px, False, 0.62, False), RES / f'mipmap-{density}' / 'ic_launcher_foreground.png')

    splash = {'mdpi': 120, 'hdpi': 180, 'xhdpi': 240, 'xxhdpi': 360, 'xxxhdpi': 480}
    for density, px in splash.items():
        save_png(composition(px, False, 0.80, False), RES / f'drawable-{density}' / 'splash_logo.png')


if __name__ == '__main__':
    main()
