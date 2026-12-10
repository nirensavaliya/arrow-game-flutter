"""Builds 3 Google Ads App-campaign videos (portrait, landscape, square)
from a real gameplay screen recording.

Usage:
  python3 -I marketing/make_videos.py <gameplay.mp4> <hook_screenshot.png>

<gameplay.mp4>      1080x2400 recording: level solved, then "Level cleared".
<hook_screenshot>   1080x2400 screenshot of a dense board (shown first).

Writes marketing/out/videos/arrow_escape_{portrait,landscape,square}.mp4
"""
import os
import subprocess
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_images import ACCENT, CYAN, MUTED, WHITE, button, font, gradient, icon, text_center  # noqa: E402

ROOT = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(ROOT)
OUT = os.path.join(ROOT, "out", "videos")
TMP = os.path.join(ROOT, "out", "tmp")
SFX = os.path.join(PROJ, "assets", "audios", "arrow.wav")

# Gameplay timing (seconds in the source recording).
SOLVE_START, SOLVE_END, CLEAR_END = 2.0, 17.6, 22.5
SPEED = 1.8
HOOK = 2.5
END_CARD = 3.5

# Crop of the phone recording: drop status bar and the bottom toolbar.
CROP_Y, CROP_H = 100, 2000  # 1080 x 2000

LAYOUTS = {
    # name: (W, H, gameplay height, gameplay x, gameplay y)
    "portrait": (1080, 1920, 1420, None, 330),
    "landscape": (1920, 1080, 1000, 1260, 40),
    "square": (1080, 1080, 800, None, 150),
}

CAPTIONS = [
    "Can you clear the board?",
    "Tap the arrows in the right order",
    "So satisfying!",
]


def gp_size(layout):
    W, H, gh, gx, gy = LAYOUTS[layout]
    gw = round(1080 * gh / CROP_H / 2) * 2
    if gx is None:
        gx = (W - gw) // 2
    return gw, gh, gx, gy


def make_background(layout):
    W, H, *_ = LAYOUTS[layout]
    gw, gh, gx, gy = gp_size(layout)
    img = gradient(W, H).convert("RGBA")
    d = ImageDraw.Draw(img)
    # glowing frame behind the gameplay
    pad = 10
    d.rounded_rectangle((gx - pad, gy - pad, gx + gw + pad, gy + gh + pad), 28, fill=(18, 18, 30, 255),
                        outline=ACCENT + (255,), width=5)
    if layout == "portrait":
        button(d, W / 2, 1790, "PLAY FREE", font("Bold", 46), 92)
    elif layout == "square":
        button(d, W / 2, 978, "PLAY FREE", font("Bold", 38), 76)
    else:
        ic = icon(120)
        img.paste(ic, (90, 90), ic)
        d.text((230, 112), "Arrow Escape", font=font("Black", 64), fill=WHITE)
        d.text((90, 700), "Satisfying logic puzzle", font=font("Medium", 40), fill=MUTED)
        d.text((90, 760), "Endless levels · Free to play", font=font("Medium", 40), fill=MUTED)
        button(d, 290, 880, "PLAY FREE", font("Bold", 48), 96)
    path = os.path.join(TMP, f"bg_{layout}.png")
    img.save(path)
    return path


def make_caption(layout, i, text):
    W, H, *_ = LAYOUTS[layout]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if layout == "portrait":
        text_center(d, W / 2, 70, "Arrow Escape", font("Black", 72), WHITE)
        text_center(d, W / 2, 190, text, font("Bold", 56), CYAN)
    elif layout == "square":
        text_center(d, W / 2, 40, text, font("Bold", 58), CYAN)
    else:
        # wrap into 2 lines on the left
        words = text.split()
        half = (len(words) + 1) // 2
        lines = [" ".join(words[:half]), " ".join(words[half:])]
        y = 330
        for ln in lines:
            d.text((90, y), ln, font=font("Bold", 78), fill=CYAN if ln == lines[-1] else WHITE)
            y += 100
    path = os.path.join(TMP, f"cap_{layout}_{i}.png")
    img.save(path)
    return path


def make_end_card(layout):
    W, H, *_ = LAYOUTS[layout]
    img = gradient(W, H).convert("RGBA")
    d = ImageDraw.Draw(img)
    s = min(W, H)
    isz = int(s * 0.28)
    ic = icon(isz)
    cy = H * 0.30 if H > W else H * 0.22
    img.paste(ic, (int(W / 2 - isz / 2), int(cy - isz / 2)), ic)
    y = cy + isz / 2 + s * 0.05
    text_center(d, W / 2, y, "Arrow Escape", font("Black", int(s * 0.10)), WHITE)
    y += s * 0.14
    text_center(d, W / 2, y, "Think. Trace. Escape.", font("Medium", int(s * 0.045)), MUTED)
    y += s * 0.11
    button(d, W / 2, y, "PLAY FREE", font("Bold", int(s * 0.05)), int(s * 0.10))
    y += s * 0.15
    text_center(d, W / 2, y, "Get it on Google Play", font("Medium", int(s * 0.038)), MUTED)
    path = os.path.join(TMP, f"end_{layout}.png")
    img.save(path)
    return path


def build(layout, gameplay, hook):
    W, H, *_ = LAYOUTS[layout]
    gw, gh, gx, gy = gp_size(layout)
    bg = make_background(layout)
    caps = [make_caption(layout, i, t) for i, t in enumerate(CAPTIONS)]
    end = make_end_card(layout)

    solve_len = (SOLVE_END - SOLVE_START) / SPEED
    clear_len = CLEAR_END - SOLVE_END
    gp_len = HOOK + solve_len + clear_len
    total = gp_len + END_CARD
    t1 = HOOK
    t2 = HOOK + solve_len

    crop = f"crop=1080:{CROP_H}:0:{CROP_Y},scale={gw}:{gh},setsar=1,fps=30"
    fc = (
        f"[1:v]loop=loop={int(HOOK * 30)}:size=1:start=0,trim=duration={HOOK},setpts=PTS-STARTPTS,{crop}[hook];"
        f"[0:v]trim={SOLVE_START}:{SOLVE_END},setpts=(PTS-STARTPTS)/{SPEED},{crop}[solve];"
        f"[0:v]trim={SOLVE_END}:{CLEAR_END},setpts=PTS-STARTPTS,{crop}[clear];"
        f"[hook][solve][clear]concat=n=3:v=1:a=0[gp];"
        f"[2:v]loop=loop=-1:size=1,trim=duration={total},fps=30[bg];"
        f"[bg][gp]overlay={gx}:{gy}:eof_action=pass[v0];"
        f"[3:v]loop=loop=-1:size=1,trim=duration={total},fps=30[c0];"
        f"[4:v]loop=loop=-1:size=1,trim=duration={total},fps=30[c1];"
        f"[5:v]loop=loop=-1:size=1,trim=duration={total},fps=30[c2];"
        f"[v0][c0]overlay=0:0:enable='lt(t,{t1})'[v1];"
        f"[v1][c1]overlay=0:0:enable='between(t,{t1},{t2})'[v2];"
        f"[v2][c2]overlay=0:0:enable='between(t,{t2},{gp_len})'[v3];"
        f"[6:v]loop=loop=-1:size=1,trim=duration={total},fps=30,format=rgba,"
        f"fade=t=in:st={gp_len}:d=0.4:alpha=1[endc];"
        f"[v3][endc]overlay=0:0:enable='gte(t,{gp_len})',format=yuv420p[v];"
        # soft music bed (A-minor pad) + the game's arrow sound on the end card
        f"aevalsrc='0.06*sin(2*PI*220*t)*(0.6+0.4*sin(2*PI*0.25*t))+0.05*sin(2*PI*261.63*t)"
        f"+0.045*sin(2*PI*329.63*t)+0.03*sin(2*PI*440*t)*(0.5+0.5*sin(2*PI*2*t))':s=44100:d={total},"
        f"afade=t=in:d=0.6,afade=t=out:st={total - 0.8}:d=0.8[pad];"
        f"[7:a]adelay={int(gp_len * 1000)}|{int(gp_len * 1000)},volume=0.8[sfx];"
        f"[pad][sfx]amix=inputs=2:duration=first:normalize=0[a]"
    )
    out = os.path.join(OUT, f"arrow_escape_{layout}.mp4")
    cmd = [
        "ffmpeg", "-v", "error", "-y",
        "-i", gameplay, "-i", hook, "-i", bg, *sum((["-i", c] for c in caps), []), "-i", end, "-i", SFX,
        "-filter_complex", fc, "-map", "[v]", "-map", "[a]",
        "-c:v", "libx264", "-preset", "medium", "-crf", "19", "-r", "30",
        "-c:a", "aac", "-b:a", "160k", "-t", f"{total:.2f}", "-movflags", "+faststart", out,
    ]
    subprocess.run(cmd, check=True)
    print(f"{out}  {W}x{H}  {total:.1f}s")


def main():
    gameplay, hook = sys.argv[1], sys.argv[2]
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(TMP, exist_ok=True)
    for layout in LAYOUTS:
        build(layout, gameplay, hook)


if __name__ == "__main__":
    main()
