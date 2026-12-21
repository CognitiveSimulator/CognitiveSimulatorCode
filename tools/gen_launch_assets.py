"""Generate iOS native LaunchScreen artwork matching Flutter's AmbientBackdrop & BootView.

Creates:
- ios/Runner/Assets.xcassets/LaunchImage.imageset/ (@1x, @2x, @3x) from assets/ui/brain.png
- ios/Runner/Assets.xcassets/LaunchBackground.imageset/ (@1x, @2x, @3x) matching AmbientBackdrop
"""

import json
import math
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRAIN_SRC = os.path.join(ROOT, "assets", "ui", "brain.png")
ASSETS_DIR = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets")
LAUNCH_IMAGE_DIR = os.path.join(ASSETS_DIR, "LaunchImage.imageset")
LAUNCH_BG_DIR = os.path.join(ASSETS_DIR, "LaunchBackground.imageset")

# Exact stops from lib/core/theme.dart -> AmbientBackdrop
STOPS = [
    (0.00, (0x00, 0x68, 0x79)),
    (0.52, (0x00, 0x39, 0x43)),
    (1.00, (0x00, 0x17, 0x20)),
]


def _lerp_color(t: float) -> tuple[int, int, int]:
    if t <= STOPS[0][0]:
        return STOPS[0][1]
    if t >= STOPS[-1][0]:
        return STOPS[-1][1]
    for i in range(len(STOPS) - 1):
        t0, c0 = STOPS[i]
        t1, c1 = STOPS[i + 1]
        if t <= t1:
            u = (t - t0) / (t1 - t0)
            return (
                int(round(c0[0] + (c1[0] - c0[0]) * u)),
                int(round(c0[1] + (c1[1] - c0[1]) * u)),
                int(round(c0[2] + (c1[2] - c0[2]) * u)),
            )
    return STOPS[-1][1]


def render_radial_backdrop(width: int, height: int) -> Image.Image:
    """Render AmbientBackdrop radial gradient: center Alignment(0, -0.32), radius 1.18."""
    cx = width * 0.5
    cy = height * 0.34  # Alignment(0, -0.32) -> (1 + -0.32) / 2 = 0.34
    # Flutter RadialGradient radius is relative to shortestSide
    radius = min(width, height) * 1.18
    inv_r = 1.0 / max(radius, 1.0)

    # Precompute 1024-step lookup table for speed
    lut = [_lerp_color(i / 1023.0) for i in range(1024)]

    buf = bytearray(width * height * 3)
    idx = 0
    for y in range(height):
        dy = y - cy
        dy2 = dy * dy
        for x in range(width):
            dx = x - cx
            t = math.sqrt(dx * dx + dy2) * inv_r
            if t > 1.0:
                t = 1.0
            r, g, b = lut[int(t * 1023.0)]
            buf[idx] = r
            buf[idx + 1] = g
            buf[idx + 2] = b
            idx += 3

    return Image.frombytes("RGB", (width, height), bytes(buf))


def write_imageset_json(folder: str, base_name: str) -> None:
    payload = {
        "images": [
            {"filename": f"{base_name}.png", "idiom": "universal", "scale": "1x"},
            {"filename": f"{base_name}@2x.png", "idiom": "universal", "scale": "2x"},
            {"filename": f"{base_name}@3x.png", "idiom": "universal", "scale": "3x"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(folder, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2)
        f.write("\n")


def main() -> None:
    if not os.path.exists(BRAIN_SRC):
        raise SystemExit(f"Brain artwork not found: {BRAIN_SRC}")

    # 1. LaunchImage (200x160 pt -> matches BootView emblem size)
    os.makedirs(LAUNCH_IMAGE_DIR, exist_ok=True)
    brain = Image.open(BRAIN_SRC).convert("RGBA")
    for suffix, scale in [("", 1), ("@2x", 2), ("@3x", 3)]:
        w, h = 200 * scale, 160 * scale
        out = brain.resize((w, h), Image.Resampling.LANCZOS)
        out_path = os.path.join(LAUNCH_IMAGE_DIR, f"LaunchImage{suffix}.png")
        out.save(out_path, "PNG", optimize=True)
        print(f"Wrote {out_path} ({w}x{h}, {os.path.getsize(out_path)} bytes)")
    write_imageset_json(LAUNCH_IMAGE_DIR, "LaunchImage")

    # 2. LaunchBackground (smooth radial backdrop)
    os.makedirs(LAUNCH_BG_DIR, exist_ok=True)
    master_bg = render_radial_backdrop(645, 1398)
    for suffix, (w, h) in [
        ("", (215, 466)),
        ("@2x", (430, 932)),
        ("@3x", (645, 1398)),
    ]:
        out = master_bg if (w, h) == master_bg.size else master_bg.resize((w, h), Image.Resampling.LANCZOS)
        out_path = os.path.join(LAUNCH_BG_DIR, f"LaunchBackground{suffix}.png")
        out.save(out_path, "PNG", optimize=True)
        print(f"Wrote {out_path} ({w}x{h}, {os.path.getsize(out_path)} bytes)")
    write_imageset_json(LAUNCH_BG_DIR, "LaunchBackground")


if __name__ == "__main__":
    main()
