"""Builds the Android and iOS launcher icons from tool/app_icon/icon.png.

Run from the repo root after replacing icon.png (square, 1024 px):
    python3 tool/app_icon/make_icons.py

Android: legacy square icons (API < 26) and an adaptive icon (API 26+). The
adaptive foreground is the whole drawing over the 72 dp the launcher shows,
its edge pixels stretched out to the 108 dp canvas (parallax and mask motion
show a little more), so the ribbon running off the edge keeps running under
any mask. The background colour is the picture's most common colour.
iOS: every size in AppIcon.appiconset, without alpha (App Store rule).
"""

from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = Image.open(Path(__file__).with_name("icon.png")).convert("RGB")
RES = ROOT / "android/app/src/main/res"
IOS = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def resized(size: int) -> Image.Image:
    return SRC.resize((size, size), Image.LANCZOS)


bg = Counter(map(tuple, np.asarray(SRC).reshape(-1, 3).tolist())).most_common(1)[0][0]

for name, scale in DENSITIES.items():
    folder = RES / f"mipmap-{name}"
    resized(round(48 * scale)).save(folder / "ic_launcher.png")
    canvas = round(108 * scale)
    art = np.asarray(resized(round(72 * scale)))
    pad = canvas - art.shape[0]
    before = pad // 2
    fg = np.pad(art, ((before, pad - before), (before, pad - before), (0, 0)), mode="edge")
    Image.fromarray(fg).save(folder / "ic_launcher_foreground.png")

(RES / "mipmap-anydpi-v26").mkdir(exist_ok=True)
(RES / "mipmap-anydpi-v26/ic_launcher.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
    "</adaptive-icon>\n"
)
(RES / "values/ic_launcher_background.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
    '    <color name="ic_launcher_background">#{:02X}{:02X}{:02X}</color>\n'
    "</resources>\n".format(*bg)
)

for png in IOS.glob("Icon-App-*.png"):
    resized(Image.open(png).width).save(png)

print("background #{:02X}{:02X}{:02X}".format(*bg))
