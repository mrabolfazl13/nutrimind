from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
BRAND = ROOT / 'docs' / 'branding'

DEEP = (6, 37, 33)
TEAL = (17, 122, 111)
MINT_LIGHT = (153, 244, 214)
MINT_DEEP = (74, 181, 160)
CREAM_LIGHT = (253, 250, 242)
CREAM_DEEP = (232, 218, 192)

SCALE = 4
RING_START = 128.0
RING_SWEEP = 284.0
PLATE_RADIUS = 0.335
CUTLERY_TILT = -9.0


def mix(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def diagonal_gradient(size: int, start: tuple[int, int, int], end: tuple[int, int, int]) -> Image.Image:
    """A soft diagonal wash, computed small and upscaled to stay cheap."""
    n = 256
    img = Image.new('RGB', (n, n))
    px = img.load()
    for y in range(n):
        for x in range(n):
            t = (x + y) / (2 * (n - 1))
            px[x, y] = mix(start, end, t)
    return img.resize((size, size), Image.Resampling.BICUBIC)


def radial_light(size: int, cx: float, cy: float, radius: float, color: tuple[int, int, int], alpha: int) -> Image.Image:
    n = 256
    mask = Image.new('L', (n, n), 0)
    px = mask.load()
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - cx * n, y - cy * n) / (radius * n)
            px[x, y] = max(0, min(alpha, int(alpha * (1 - d) ** 2)))
    layer = Image.new('RGBA', (size, size), color + (0,))
    layer.putalpha(mask.resize((size, size), Image.Resampling.BICUBIC))
    return layer


def rounded_mask(size: int) -> Image.Image:
    """Soft rounded-square silhouette for the legacy launcher icon."""
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=int(size * 0.245), fill=255
    )
    return mask


def circle_mask(size: int, cx: float, cy: float, radius: float) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).ellipse(
        (cx - radius, cy - radius, cx + radius, cy + radius), fill=255
    )
    return mask


def ring_mask(size: int, cx: float, cy: float, radius: float, width: float) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    draw = ImageDraw.Draw(mask)
    box = (cx - radius, cy - radius, cx + radius, cy + radius)
    draw.arc(box, start=RING_START, end=RING_START + RING_SWEEP, fill=255, width=width)
    for angle in (RING_START, RING_START + RING_SWEEP):
        rad = math.radians(angle)
        x = cx + radius * math.cos(rad)
        y = cy + radius * math.sin(rad)
        draw.ellipse(
            (x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=255
        )
    return mask


def draw_cutlery(size: int, cx: float, cy: float, unit: float) -> Image.Image:
    """A fork and a knife on the plate, drawn upright then tilted as one mark."""
    layer = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    ink = DEEP + (235,)
    tip = cy - unit * 0.195
    heel = cy + unit * 0.205
    stem = cy + unit * 0.035
    stem_w = max(3, int(unit * 0.027))

    # Fork: three tines joined by a short shoulder, then a rounded handle.
    fx = cx - unit * 0.093
    for offset in (-0.027, 0.0, 0.027):
        x = fx + unit * offset
        draw.rounded_rectangle(
            (x - unit * 0.0075, tip, x + unit * 0.0075, stem + unit * 0.005),
            radius=unit * 0.006,
            fill=ink,
        )
    draw.rounded_rectangle(
        (fx - unit * 0.033, stem, fx + unit * 0.033, stem + unit * 0.033),
        radius=unit * 0.012,
        fill=ink,
    )
    draw.rounded_rectangle(
        (fx - stem_w / 2, stem + unit * 0.022, fx + stem_w / 2, heel),
        radius=unit * 0.010,
        fill=ink,
    )

    # Knife: a tapered blade with a mint glint and the same rounded handle.
    kx = cx + unit * 0.093
    draw.polygon(
        [
            (kx - unit * 0.019, tip + unit * 0.010),
            (kx + unit * 0.019, tip + unit * 0.048),
            (kx + unit * 0.019, stem),
            (kx - unit * 0.019, stem),
        ],
        fill=ink,
    )
    draw.line(
        ((kx - unit * 0.010, tip + unit * 0.032), (kx - unit * 0.009, stem - unit * 0.012)),
        fill=MINT_LIGHT + (155,),
        width=max(1, int(unit * 0.005)),
    )
    draw.rounded_rectangle(
        (kx - stem_w / 2, stem, kx + stem_w / 2, heel),
        radius=unit * 0.010,
        fill=ink,
    )

    return layer.rotate(CUTLERY_TILT, resample=Image.Resampling.BICUBIC, center=(cx, cy))


def composition(size: int, with_background: bool, content_scale: float, rounded: bool) -> Image.Image:
    big = size * SCALE
    unit = big * content_scale
    cx = cy = big / 2

    if with_background:
        base = diagonal_gradient(big, DEEP, TEAL).convert('RGBA')
        base = Image.alpha_composite(
            base, radial_light(big, 0.24, 0.16, 0.72, (109, 227, 199), 78)
        )
        base = Image.alpha_composite(
            base, radial_light(big, 0.86, 0.90, 0.65, (4, 28, 25), 70)
        )
    else:
        base = Image.new('RGBA', (big, big), (0, 0, 0, 0))

    # The open ring is the daily energy budget around the meal.
    ring_r = unit * 0.50
    ring_w = max(3, int(unit * 0.044))
    mask = ring_mask(big, cx, cy, ring_r, ring_w)
    bloom = mask.filter(ImageFilter.GaussianBlur(unit * 0.030)).point(lambda v: int(v * 0.34))
    glow = Image.new('RGBA', (big, big), MINT_LIGHT + (0,))
    glow.putalpha(bloom)
    base = Image.alpha_composite(base, glow)
    sheen = diagonal_gradient(big, MINT_LIGHT, MINT_DEEP).convert('RGBA')
    sheen.putalpha(mask)
    base = Image.alpha_composite(base, sheen)

    base = Image.alpha_composite(
        base,
        radial_light(big, 0.5, 0.5, unit * 0.44 / big, (168, 240, 220), 26),
    )

    plate_r = unit * PLATE_RADIUS
    plate_mask = circle_mask(big, cx, cy, plate_r)
    shadow_mask = circle_mask(big, cx, cy + unit * 0.022, plate_r)
    shadow_mask = shadow_mask.filter(ImageFilter.GaussianBlur(unit * 0.034))
    shadow = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    shadow.putalpha(shadow_mask.point(lambda v: int(v * 0.48)))
    base = Image.alpha_composite(base, shadow)

    plate = diagonal_gradient(big, CREAM_LIGHT, CREAM_DEEP).convert('RGBA')
    plate.putalpha(plate_mask)
    base = Image.alpha_composite(base, plate)
    base = Image.alpha_composite(
        base, radial_light(big, 0.44, 0.40, plate_r / big * 1.05, (255, 255, 255), 46)
    )

    rim = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(rim).ellipse(
        (cx - plate_r * 0.86, cy - plate_r * 0.86, cx + plate_r * 0.86, cy + plate_r * 0.86),
        outline=DEEP + (46,),
        width=max(1, int(unit * 0.005)),
    )
    base = Image.alpha_composite(base, rim)

    cutlery = draw_cutlery(big, cx, cy, unit)
    cutlery.putalpha(Image.composite(cutlery.getchannel('A'), Image.new('L', (big, big), 0), plate_mask))
    base = Image.alpha_composite(base, cutlery)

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
        save_png(composition(px, False, 0.62, False), RES / f'mipmap-{density}' / 'ic_launcher_foreground.png')

    splash = {'mdpi': 120, 'hdpi': 180, 'xhdpi': 240, 'xxhdpi': 360, 'xxxhdpi': 480}
    for density, px in splash.items():
        save_png(composition(px, False, 0.80, False), RES / f'drawable-{density}' / 'splash_logo.png')


if __name__ == '__main__':
    main()
