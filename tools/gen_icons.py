"""Convert AI-generated 1024x1024 icon into opaque iOS AppIcon.appiconset & Windows ICO.

Strips any alpha channel (Apple App Store Connect rejects transparent app icons with ITMS-90717).
"""

import json
import os
import sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_ICON = os.path.join(ROOT, "assets", "icon", "app_icon_raw.png")
OPAQUE_MASTER = os.path.join(ROOT, "assets", "icon", "app_icon_1024.png")
IOS_ICONSET = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
WIN_ICO = os.path.join(ROOT, "windows", "runner", "resources", "app_icon.ico")

IOS_SPECS = [
    ("Icon-App-20x20@1x.png", 20, "20x20", "1x", "ipad"),
    ("Icon-App-20x20@2x.png", 40, "20x20", "2x", "iphone"),
    ("Icon-App-20x20@2x.png", 40, "20x20", "2x", "ipad"),
    ("Icon-App-20x20@3x.png", 60, "20x20", "3x", "iphone"),
    ("Icon-App-29x29@1x.png", 29, "29x29", "1x", "iphone"),
    ("Icon-App-29x29@1x.png", 29, "29x29", "1x", "ipad"),
    ("Icon-App-29x29@2x.png", 58, "29x29", "2x", "iphone"),
    ("Icon-App-29x29@2x.png", 58, "29x29", "2x", "ipad"),
    ("Icon-App-29x29@3x.png", 87, "29x29", "3x", "iphone"),
    ("Icon-App-40x40@1x.png", 40, "40x40", "1x", "ipad"),
    ("Icon-App-40x40@2x.png", 80, "40x40", "2x", "iphone"),
    ("Icon-App-40x40@2x.png", 80, "40x40", "2x", "ipad"),
    ("Icon-App-40x40@3x.png", 120, "40x40", "3x", "iphone"),
    ("Icon-App-60x60@2x.png", 120, "60x60", "2x", "iphone"),
    ("Icon-App-60x60@3x.png", 180, "60x60", "3x", "iphone"),
    ("Icon-App-76x76@1x.png", 76, "76x76", "1x", "ipad"),
    ("Icon-App-76x76@2x.png", 152, "76x76", "2x", "ipad"),
    ("Icon-App-83.5x83.5@2x.png", 167, "83.5x83.5", "2x", "ipad"),
    ("Icon-App-1024x1024@1x.png", 1024, "1024x1024", "1x", "ios-marketing"),
]


def make_opaque_square(src_path: str) -> Image.Image:
    im = Image.open(src_path).convert("RGBA")
    bg = Image.new("RGBA", im.size, (4, 10, 17, 255))
    bg.alpha_composite(im)
    rgb = bg.convert("RGB")
    w, h = rgb.size
    side = min(w, h)
    left = (w - side) // 2
    top = (h - side) // 2
    rgb = rgb.crop((left, top, left + side, top + side))
    return rgb.resize((1024, 1024), Image.Resampling.LANCZOS)


def main() -> None:
    src = sys.argv[1] if len(sys.argv) > 1 else RAW_ICON
    if not os.path.exists(src):
        raise SystemExit(f"Source icon not found: {src}")

    os.makedirs(os.path.dirname(OPAQUE_MASTER), exist_ok=True)
    master = make_opaque_square(src)
    master.save(OPAQUE_MASTER, "PNG")
    print(f"Saved opaque 1024x1024 master: {OPAQUE_MASTER}")

    if os.path.isdir(os.path.dirname(IOS_ICONSET)):
        os.makedirs(IOS_ICONSET, exist_ok=True)
        generated = set()
        images_json = []
        for fname, px, size_str, scale, idiom in IOS_SPECS:
            if fname not in generated:
                resized = master.resize((px, px), Image.Resampling.LANCZOS)
                resized.save(os.path.join(IOS_ICONSET, fname), "PNG")
                generated.add(fname)
            images_json.append({
                "filename": fname,
                "idiom": idiom,
                "scale": scale,
                "size": size_str,
            })
        with open(os.path.join(IOS_ICONSET, "Contents.json"), "w", encoding="utf-8") as f:
            json.dump({"images": images_json, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        print(f"Generated {len(generated)} iOS AppIcon files in {IOS_ICONSET}")

    if os.path.isdir(os.path.dirname(WIN_ICO)):
        master.save(WIN_ICO, format="ICO", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
        print(f"Generated Windows ICO: {WIN_ICO}")


if __name__ == "__main__":
    main()
