"""
Resonance App Icon Generator
Design: 5-bar equalizer on deep-dark background with accent glow
Colors match the app theme: #0A0A0F bg, #FF2D55 accent, purple-pink gradient
"""

import math
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024

# ── Palette ──────────────────────────────────────────────────────────────────
BG       = (10, 10, 15, 255)       # #0A0A0F
ACCENT   = (255, 45, 85)           # #FF2D55
ACCENT_L = (255, 100, 140)         # lighter pink
PURPLE   = (139, 92, 246)          # #8B5CF6
GLOW_C   = (255, 30, 75)           # glow color


def lerp_color(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))


def make_gradient_bar(w, h, top_color, bot_color):
    """Create a vertical gradient rectangle as RGBA image."""
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    for y in range(h):
        t = y / max(h - 1, 1)
        r, g, b = lerp_color(top_color, bot_color, t)
        for x in range(w):
            img.putpixel((x, y), (r, g, b, 255))
    return img


def rounded_rect_mask(w, h, radius):
    """Create a rounded-rectangle alpha mask."""
    mask = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
    return mask


def add_shine(bar_img, w, h):
    """Add a white top-shine overlay to bar."""
    shine = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(shine)
    shine_h = h // 3
    for y in range(shine_h):
        alpha = int(55 * (1 - y / shine_h))
        d.line([(0, y), (w, y)], fill=(255, 255, 255, alpha))
    return Image.alpha_composite(bar_img, shine)


def radial_glow(size, cx, cy, radius, color, max_alpha=120):
    """Create a radial glow layer."""
    layer = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    steps = 60
    for i in range(steps):
        t = i / steps
        r = int(radius * (1 - t))
        alpha = int(max_alpha * (1 - t) * (1 - t))  # quadratic falloff
        d.ellipse(
            [cx - r, cy - r, cx + r, cy + r],
            fill=color + (alpha,)
        )
    return layer.filter(ImageFilter.GaussianBlur(radius=30))


# ── Build icon ────────────────────────────────────────────────────────────────

def generate_icon(output_path, size=1024):
    canvas_scale = size / 1024
    S = size

    # 1. Background
    icon = Image.new('RGBA', (S, S), BG)

    # 2. Subtle background gradient — slightly lighter/purple in center
    bg_glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    bg_glow_d = ImageDraw.Draw(bg_glow)
    for r in range(int(420 * canvas_scale), 0, -max(1, int(20 * canvas_scale))):
        t = r / (420 * canvas_scale)
        alpha = int(25 * (1 - t))
        bg_glow_d.ellipse(
            [S // 2 - r, S // 2 - r, S // 2 + r, S // 2 + r],
            fill=(30, 10, 40, alpha)
        )
    bg_glow = bg_glow.filter(ImageFilter.GaussianBlur(radius=int(50 * canvas_scale)))
    icon = Image.alpha_composite(icon, bg_glow)

    # 3. Glow behind bars
    glow = radial_glow(
        S,
        cx=S // 2,
        cy=S // 2 + int(10 * canvas_scale),
        radius=int(340 * canvas_scale),
        color=GLOW_C,
        max_alpha=100,
    )
    icon = Image.alpha_composite(icon, glow)

    # 4. Draw equalizer bars
    bar_heights_ratio = [0.36, 0.64, 0.94, 0.64, 0.36]
    max_bar_h = int(380 * canvas_scale)
    bar_w    = int(88 * canvas_scale)
    bar_gap  = int(22 * canvas_scale)
    radius   = bar_w // 2          # fully rounded tops
    num_bars = len(bar_heights_ratio)
    total_w  = num_bars * bar_w + (num_bars - 1) * bar_gap
    start_x  = (S - total_w) // 2
    center_y = S // 2 + int(15 * canvas_scale)

    bars_layer = Image.new('RGBA', (S, S), (0, 0, 0, 0))

    for i, hr in enumerate(bar_heights_ratio):
        bh = max(int(hr * max_bar_h), int(24 * canvas_scale))
        x0 = start_x + i * (bar_w + bar_gap)
        y0 = center_y - bh // 2
        y1 = center_y + bh // 2

        # Middle bar gets purest accent; outer bars lean slightly purple
        dist = abs(i - (num_bars - 1) / 2) / ((num_bars - 1) / 2)
        top_c   = lerp_color(ACCENT_L, lerp_color(ACCENT_L, PURPLE, dist * 0.35), 0.0)
        bot_c   = lerp_color(ACCENT,   lerp_color(ACCENT,   PURPLE, dist * 0.35), 0.0)

        # Create gradient bar
        bar = make_gradient_bar(bar_w, bh, top_c, bot_c)

        # Apply shine
        bar = add_shine(bar, bar_w, bh)

        # Apply rounded mask
        mask = rounded_rect_mask(bar_w, bh, radius)
        bar.putalpha(mask)

        bars_layer.paste(bar, (x0, y0), bar)

    # 5. Soft shadow/glow behind bars for depth
    shadow = bars_layer.filter(ImageFilter.GaussianBlur(radius=int(18 * canvas_scale)))
    icon = Image.alpha_composite(icon, shadow)

    # 6. Composite crisp bars on top
    icon = Image.alpha_composite(icon, bars_layer)

    # 7. Horizontal center line (subtle)
    line_layer = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    line_d = ImageDraw.Draw(line_layer)
    lw = int(2 * canvas_scale)
    line_d.line(
        [(start_x - int(10 * canvas_scale), center_y + bh // 2 + int(14 * canvas_scale)),
         (start_x + total_w + int(10 * canvas_scale), center_y + bh // 2 + int(14 * canvas_scale))],
        fill=(255, 45, 85, 50),
        width=lw
    )
    icon = Image.alpha_composite(icon, line_layer)

    # 8. Convert to RGB (remove alpha) for platforms that need solid bg
    final = Image.new('RGB', (S, S), (10, 10, 15))
    final.paste(icon, mask=icon.split()[3])

    final.save(output_path)
    print(f"  saved {output_path} ({size}x{size})")
    return final


if __name__ == '__main__':
    import os

    assets = os.path.dirname(os.path.abspath(__file__))
    root   = os.path.dirname(assets)

    print("Generating Resonance icons...")

    # Main source icon (used by flutter_launcher_icons)
    generate_icon(os.path.join(assets, 'app_icon.png'), size=1024)

    # Web icons
    web_icons = os.path.join(root, 'web', 'icons')
    os.makedirs(web_icons, exist_ok=True)

    for sz in [192, 512]:
        generate_icon(os.path.join(web_icons, f'Icon-{sz}.png'), size=sz)
        generate_icon(os.path.join(web_icons, f'Icon-maskable-{sz}.png'), size=sz)

    # Favicon: PIL auto-resizes from 1024 source
    with Image.open(os.path.join(assets, 'app_icon.png')) as src:
        src.save(
            os.path.join(root, 'web', 'favicon.ico'),
            format='ICO',
            sizes=[(16, 16), (32, 32), (48, 48), (64, 64)],
        )
    print(f"  saved web/favicon.ico (16/32/48/64px)")

    # Windows tray ICO (multi-size 16-256px)
    ico_tmp = os.path.join(assets, '_ico256.png')
    generate_icon(ico_tmp, size=256)
    ico_path = os.path.join(root, 'windows', 'runner', 'resources', 'app_icon.ico')
    with Image.open(ico_tmp) as src:
        src.save(
            ico_path,
            format='ICO',
            sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
        )
    print(f"  saved windows/runner/resources/app_icon.ico")
    import shutil
    shutil.copy(ico_path, os.path.join(assets, 'app_icon.ico'))
    print(f"  saved assets/app_icon.ico")

    os.remove(ico_tmp)

    print("\nAll icons generated!")
