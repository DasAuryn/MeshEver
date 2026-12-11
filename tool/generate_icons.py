"""Regenerate the neutral radio icon PNGs. Requires Python 3 and Pillow."""

import json
from math import cos, radians, sin
from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
ANDROID_RES = ROOT / "android/app/src/main/res"
IOS_ICONS = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
BACKGROUND = "#26343C"
FOREGROUND = "#F4F7F8"


def radio_icon(size):
    canvas = Image.new("RGB", (size, size), BACKGROUND)
    draw = ImageDraw.Draw(canvas)
    center = size / 2

    def dot(x, y, radius):
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=FOREGROUND)

    dot(center, center, size * 0.06)
    stroke = round(size * 0.052)
    for radius in (size * 0.18, size * 0.32):
        half_extent = radius + stroke / 2
        bounds = (center - half_extent, center - half_extent, center + half_extent, center + half_extent)
        for start, end in ((-47, 47), (133, 227)):
            draw.arc(bounds, start, end, fill=FOREGROUND, width=stroke)
            for angle in (start, end):
                x = center + radius * cos(radians(angle))
                y = center + radius * sin(radians(angle))
                dot(x, y, stroke / 2)
    return canvas


def main():
    outputs = {ROOT / "assets/brand/meshever-mark-192.png": 192}
    for density, pixels in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        outputs[ANDROID_RES / f"mipmap-{density}/ic_launcher.png"] = pixels
    for entry in json.loads((IOS_ICONS / "Contents.json").read_text())["images"]:
        points = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].removesuffix("x"))
        outputs[IOS_ICONS / entry["filename"]] = round(points * scale)

    master = radio_icon(2048)
    for path, pixels in outputs.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        master.resize((pixels, pixels), Image.Resampling.LANCZOS).save(path)


if __name__ == "__main__":
    main()
