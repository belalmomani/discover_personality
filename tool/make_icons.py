#!/usr/bin/env python3
"""Generates the launcher icons (tool/android_icons) and Play Store graphics (store_assets).
Needs Pillow. Run once locally; the CI only copies the generated PNGs (see patch_android.py)."""
import math, os
from PIL import Image, ImageDraw, ImageFont

TEAL_TOP, TEAL_BOTTOM, WHITE = (0, 128, 124), (0, 77, 82), (255, 255, 255)

def gradient(w, h):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        c = tuple(int(TEAL_TOP[i] + (TEAL_BOTTOM[i] - TEAL_TOP[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    return img

def star_points(cx, cy, r_out, r_in, n=4, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = rot + i * math.pi / n
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts

def draw_mark(img, cx, cy, size):
    """Four-point 'discovery' star inside a ring, with a small spark."""
    d = ImageDraw.Draw(img, "RGBA")
    s = size
    d.ellipse([cx - s * .46, cy - s * .46, cx + s * .46, cy + s * .46], outline=WHITE + (235,), width=max(2, int(s * .035)))
    d.polygon(star_points(cx, cy, s * .36, s * .085), fill=WHITE)
    d.ellipse([cx + s * .20 - s * .035, cy - s * .30 - s * .035, cx + s * .20 + s * .035, cy - s * .30 + s * .035], fill=WHITE + (235,))

def icon(px):
    big = 1024
    img = gradient(big, big)
    draw_mark(img, big / 2, big / 2, big * .78)
    return img.resize((px, px), Image.LANCZOS)

os.makedirs("store_assets", exist_ok=True)
icon(512).save("store_assets/icon-512.png")
for name, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    d = f"tool/android_icons/mipmap-{name}"
    os.makedirs(d, exist_ok=True)
    icon(px).save(f"{d}/ic_launcher.png")

# Feature graphic 1024x500 (Arabic text shaped with raqm)
W, H = 1024, 500
fg = gradient(W, H)
draw_mark(fg, 770, 250, 380)
d = ImageDraw.Draw(fg)
def font(size):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()
def centered(text, cx, cy, size, fill):
    f = font(size)
    l, t, r, b = d.textbbox((0, 0), text, font=f, direction="rtl", language="ar")
    d.text((cx - (r - l) / 2 - l, cy - (b - t) / 2 - t), text, font=f, fill=fill, direction="rtl", language="ar")
centered("اكتشف شخصيتك", 300, 205, 58, WHITE)
centered("MBTI  ·  Enneagram  ·  تحليل متكامل", 300, 290, 24, (205, 235, 233))
fg.save("store_assets/feature-graphic-1024x500.png")
print("icons + store assets generated")
