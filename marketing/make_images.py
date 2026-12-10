"""Builds Google Ads App-campaign images from real gameplay screenshots.

Usage: python3 -I marketing/make_images.py <screenshot1.png> [<screenshot2.png> ...]
Writes marketing/out/images/*.png in the 3 ratios App campaigns accept:
  landscape 1200x628 (1.91:1), square 1200x1200 (1:1), portrait 1200x1500 (4:5)
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(ROOT)
FONTS = os.path.join(PROJ, "assets", "fonts")
ICON = os.path.join(PROJ, "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png")
OUT = os.path.join(ROOT, "out", "images")

BG_TOP = (14, 10, 46)
BG_BOTTOM = (40, 16, 92)
ACCENT = (125, 92, 255)
CYAN = (64, 196, 255)
WHITE = (255, 255, 255)
MUTED = (196, 190, 235)


def font(weight, size):
    return ImageFont.truetype(os.path.join(FONTS, f"Outfit-{weight}.ttf"), size)


def gradient(w, h):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(int(BG_TOP[i] + (BG_BOTTOM[i] - BG_TOP[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    # soft glow blobs
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    r = int(max(w, h) * 0.35)
    d.ellipse((-r // 2, -r // 2, r, r), fill=ACCENT + (90,))
    d.ellipse((w - r, h - r, w + r // 2, h + r // 2), fill=CYAN + (70,))
    glow = glow.filter(ImageFilter.GaussianBlur(r // 3))
    img.paste(glow, (0, 0), glow)
    return img


def phone(shot, height):
    """Screenshot inside a rounded phone frame with a glow."""
    s = Image.open(shot).convert("RGB")
    w = int(s.width * height / s.height)
    s = s.resize((w, height), Image.LANCZOS)
    pad = max(6, height // 60)
    radius = height // 18
    frame = Image.new("RGBA", (w + pad * 2, height + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle((0, 0, frame.width - 1, frame.height - 1), radius + pad, fill=(18, 18, 30, 255),
                        outline=ACCENT + (255,), width=max(2, pad // 2))
    mask = Image.new("L", (w, height), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, height - 1), radius, fill=255)
    frame.paste(s, (pad, pad), mask)
    shadow = Image.new("RGBA", (frame.width + 80, frame.height + 80), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((40, 40, 40 + frame.width, 40 + frame.height), radius + pad,
                                             fill=ACCENT + (150,))
    shadow = shadow.filter(ImageFilter.GaussianBlur(28))
    shadow.paste(frame, (40, 40), frame)
    return shadow


def icon(size):
    i = Image.open(ICON).convert("RGBA").resize((size, size), Image.LANCZOS)
    return i


def text_center(d, cx, y, text, f, fill):
    w = d.textlength(text, font=f)
    d.text((cx - w / 2, y), text, font=f, fill=fill)


def button(d, cx, y, text, f, h):
    w = d.textlength(text, font=f) + h * 1.4
    x0, x1 = cx - w / 2, cx + w / 2
    d.rounded_rectangle((x0, y, x1, y + h), h // 2, fill=ACCENT)
    tw = d.textlength(text, font=f)
    d.text((cx - tw / 2, y + h * 0.17), text, font=f, fill=WHITE)


def landscape(shot, name):
    W, H = 1200, 628
    img = gradient(W, H).convert("RGBA")
    ph = phone(shot, 560)
    img.paste(ph, (W - ph.width - 30, (H - ph.height) // 2), ph)
    d = ImageDraw.Draw(img)
    img.paste(icon(110), (70, 70), icon(110))
    d.text((200, 88), "Arrow Escape", font=font("Black", 56), fill=WHITE)
    d.text((70, 230), "Tap the arrows.", font=font("Bold", 60), fill=WHITE)
    d.text((70, 300), "Clear the board!", font=font("Bold", 60), fill=CYAN)
    d.text((70, 390), "Satisfying logic puzzle · Endless levels", font=font("Medium", 28), fill=MUTED)
    button(d, 230, 470, "PLAY FREE", font("Bold", 36), 70)
    img.convert("RGB").save(os.path.join(OUT, f"{name}_landscape_1200x628.png"))


def square(shot, name):
    W = H = 1200
    img = gradient(W, H).convert("RGBA")
    d = ImageDraw.Draw(img)
    text_center(d, W / 2, 60, "Arrow Escape", font("Black", 92), WHITE)
    text_center(d, W / 2, 175, "Can you clear the board?", font("Bold", 50), CYAN)
    ph = phone(shot, 760)
    img.paste(ph, ((W - ph.width) // 2, 250), ph)
    d = ImageDraw.Draw(img)
    button(d, W / 2, 1090, "PLAY FREE", font("Bold", 44), 84)
    img.convert("RGB").save(os.path.join(OUT, f"{name}_square_1200x1200.png"))


def portrait(shot, name):
    W, H = 1200, 1500
    img = gradient(W, H).convert("RGBA")
    d = ImageDraw.Draw(img)
    ic = icon(130)
    img.paste(ic, ((W - 130) // 2, 50), ic)
    text_center(d, W / 2, 195, "Arrow Escape", font("Black", 96), WHITE)
    text_center(d, W / 2, 315, "Satisfying arrow logic puzzle", font("Medium", 46), MUTED)
    ph = phone(shot, 880)
    img.paste(ph, ((W - ph.width) // 2, 380), ph)
    d = ImageDraw.Draw(img)
    button(d, W / 2, 1370, "PLAY FREE", font("Bold", 48), 92)
    img.convert("RGB").save(os.path.join(OUT, f"{name}_portrait_1200x1500.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    for i, shot in enumerate(sys.argv[1:], 1):
        name = f"arrow_{i}"
        landscape(shot, name)
        square(shot, name)
        portrait(shot, name)
        print("done", shot)


if __name__ == "__main__":
    main()
