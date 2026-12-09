#!/usr/bin/env python3
"""
乐寓钥匙（LeYu Key / AjlyPass）App Store 中国大陆合规全尺寸截图生成脚本

依赖：macOS 原生 Swift (SwiftUI ImageRenderer) + Python Pillow
产物（全部强制转换为 8-bit RGB 无透明通道 No-Alpha PNG）：
  - store_assets/appstore/iphone_6.9_1320x2868/01..05.png (1320x2868)
  - store_assets/appstore/iphone_6.5_1242x2688/01..05.png (1242x2688)
  - store_assets/appstore/iphone_6.3_1206x2622/01..05.png (1206x2622)
  - screenshots/01..05.png (660x1434) & screenshots/app_icon.png (512x512)
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
APP_ICON_SRC = (
    REPO_ROOT
    / "ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png"
)
SWIFT_RENDERER = REPO_ROOT / "scripts/render_screenshots.swift"

FILENAMES = [
    "01_hero_unlock.png",
    "02_return_home_pipeline.png",
    "03_community_gates.png",
    "04_utility_meters.png",
    "05_light_theme_privacy.png",
]

TARGETS = [
    ("store_assets/appstore/iphone_6.9_1320x2868", 1320, 2868),
    ("store_assets/appstore/iphone_6.5_1242x2688", 1242, 2688),
    ("store_assets/appstore/iphone_6.3_1206x2622", 1206, 2622),
    ("screenshots", 660, 1434),
]


def ensure_rgb_png(path: Path, expected_w: int, expected_h: int) -> None:
    with Image.open(path) as img:
        if img.size != (expected_w, expected_h):
            img = img.resize((expected_w, expected_h), Image.Resampling.LANCZOS)
        rgb = img.convert("RGB")
        rgb.save(path, format="PNG", optimize=True)

    with Image.open(path) as check:
        assert check.size == (expected_w, expected_h), (
            f"Size mismatch for {path}: {check.size} != {(expected_w, expected_h)}"
        )
        assert check.mode == "RGB", f"Mode mismatch for {path}: {check.mode} != RGB"


def main() -> int:
    if not APP_ICON_SRC.is_file():
        print(f"Error: AppIcon not found at {APP_ICON_SRC}", file=sys.stderr)
        return 1

    print("1/3 Running macOS SwiftUI native renderer...")
    subprocess.run(
        ["/usr/bin/swift", str(SWIFT_RENDERER), str(APP_ICON_SRC), str(REPO_ROOT)],
        check=True,
    )

    print("2/3 Enforcing strict 8-bit RGB (No Alpha) PNG format & dimensions...")
    for rel_dir, w, h in TARGETS:
        out_dir = REPO_ROOT / rel_dir
        for name in FILENAMES:
            ensure_rgb_png(out_dir / name, w, h)

    print("3/3 Syncing screenshots/app_icon.png (512x512 RGB)...")
    readme_icon = REPO_ROOT / "screenshots/app_icon.png"
    with Image.open(APP_ICON_SRC) as src_icon:
        resized = src_icon.convert("RGB").resize(
            (512, 512), Image.Resampling.LANCZOS
        )
        resized.save(readme_icon, format="PNG", optimize=True)
    ensure_rgb_png(readme_icon, 512, 512)

    print("All App Store screenshots and app_icon.png generated and verified (8-bit RGB, No Alpha).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
