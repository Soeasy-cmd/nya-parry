#!/usr/bin/env python3
"""
NYA! PARRY - Asset Synchronization & Normalization Pipeline
Reads raw assets from `素材/` and `assets_dropzone/`, processes:
  - White-background characters & weapons -> border-connected flood-fill transparent PNG (preserves interior whites!)
  - Red brush calligraphy on white (ui_kanji_*) -> smooth luminance matting transparent PNG
  - Black-background additive VFX (vfx_*) -> luminance-to-alpha transparent PNG
  - Full-bleed CG / Title / Boss Cards -> web-optimized JPEG (keeps WebGL2 .pck lean)
  - BGM audio -> normalized OGG (when ffmpeg available) or direct MP3 copy (Godot 4.8 native)
Outputs directly to `assets/`.
"""

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SOURCE_DIRS = [ROOT / "素材", ROOT / "assets_dropzone"]
ASSETS_DIR = ROOT / "assets"

BOSS_SLUGS = {"baojie", "shenxun", "qianyun", "geluoka", "keluodai", "qiateji"}
CHAR_SLUGS = BOSS_SLUGS | {"hakimi"}


def remove_white_bg_floodfill(img: Image.Image, white_thresh: int = 236, sat_thresh: int = 30) -> Image.Image:
    """Border-connected flood-fill white background removal with fringe de-spill.
    Preserves interior white clothing (e.g. aprons, stockings, collars) inside lineart!
    """
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    max_c = np.maximum(np.maximum(r, g), b)
    min_c = np.minimum(np.minimum(r, g), b)
    sat = max_c - min_c
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Candidate background pixels: bright and low saturation
    is_near_white = (lum >= white_thresh) & (sat <= sat_thresh)

    # Label 4-connected regions of near-white pixels
    labeled, num_features = ndimage.label(is_near_white)

    # Find labels touching the image border
    border_labels = set()
    border_labels.update(np.unique(labeled[0, :]).tolist())
    border_labels.update(np.unique(labeled[-1, :]).tolist())
    border_labels.update(np.unique(labeled[:, 0]).tolist())
    border_labels.update(np.unique(labeled[:, -1]).tolist())
    border_labels.discard(0)

    if border_labels:
        bg_mask = np.isin(labeled, list(border_labels))
    else:
        bg_mask = np.zeros_like(is_near_white, dtype=bool)

    # Also catch tiny enclosed near-white gaps between legs/arms if very bright and touching near-border?
    # Keep conservative so white aprons stay 100% solid.
    # Compute smooth edge anti-aliasing in a 2px band around the foreground boundary
    fg_mask = ~bg_mask
    dist_to_bg = ndimage.distance_transform_edt(fg_mask)
    dist_to_fg = ndimage.distance_transform_edt(bg_mask)

    alpha = np.where(fg_mask, 255.0, 0.0)

    # Soften 1.5px fringe pixels that are still somewhat bright/white-blended
    fringe = fg_mask & (dist_to_bg <= 2.0) & (lum >= 200) & (sat <= 45)
    soft_alpha = np.clip((252.0 - lum) / 52.0, 0.0, 1.0) * 255.0
    alpha = np.where(fringe, np.minimum(alpha, soft_alpha), alpha)

    # Subtle 1px anti-alias on very bright outer boundary
    outer_aa = bg_mask & (dist_to_fg <= 1.2) & (lum < 250)
    alpha = np.where(outer_aa, np.clip((252.0 - lum) / 40.0, 0.0, 0.4) * 255.0, alpha)

    # De-spill white halo on semi-transparent fringe pixels
    semi = (alpha > 5) & (alpha < 245)
    a_norm = np.clip(alpha / 255.0, 0.15, 1.0)
    for c in range(3):
        ch = arr[:, :, c]
        despilled = np.clip((ch - 255.0 * (1.0 - a_norm)) / a_norm, 0.0, 255.0)
        arr[:, :, c] = np.where(semi, despilled, ch)

    arr[:, :, 3] = np.clip(alpha, 0.0, 255.0)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def remove_white_bg_calligraphy(img: Image.Image) -> Image.Image:
    """Convert brush calligraphy on white paper to crisp RGBA."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    # Dark/saturated strokes get full alpha; white paper fades to 0
    alpha = np.clip((242.0 - lum) / 110.0, 0.0, 1.0) * 255.0
    # Boost stroke redness slightly so edges stay vivid without white halo
    a_norm = np.clip(alpha / 255.0, 0.12, 1.0)
    for c in range(3):
        arr[:, :, c] = np.clip((arr[:, :, c] - 255.0 * (1.0 - a_norm)) / a_norm, 0.0, 255.0)
    arr[:, :, 3] = alpha
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def black_bg_to_alpha_vfx(img: Image.Image) -> Image.Image:
    """Convert glowing white VFX on pure black background to clean RGBA."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.float32)
    max_c = np.maximum(np.maximum(arr[:, :, 0], arr[:, :, 1]), arr[:, :, 2])
    # Suppress jpeg compression noise near black (< 12)
    alpha = np.clip((max_c - 10.0) / 235.0, 0.0, 1.0)
    # Gamma lift slightly for rich glow
    alpha = np.power(alpha, 0.85) * 255.0
    arr[:, :, 0] = 255.0
    arr[:, :, 1] = 255.0
    arr[:, :, 2] = 255.0
    arr[:, :, 3] = np.clip(alpha, 0.0, 255.0)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def crop_and_resize_rgba(img: Image.Image, max_dim: int, pad: int = 12) -> Image.Image:
    arr = np.array(img)
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 10)
    if len(xs) > 0 and len(ys) > 0:
        x0 = max(0, int(xs.min()) - pad)
        y0 = max(0, int(ys.min()) - pad)
        x1 = min(img.width, int(xs.max()) + pad + 1)
        y1 = min(img.height, int(ys.max()) + pad + 1)
        img = img.crop((x0, y0, x1, y1))

    w, h = img.size
    if max(w, h) > max_dim:
        scale = max_dim / float(max(w, h))
        img = img.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.Resampling.LANCZOS)
    return img


def resize_rgb(img: Image.Image, max_w: int, max_h: int) -> Image.Image:
    img = img.convert("RGB")
    w, h = img.size
    scale = min(max_w / float(w), max_h / float(h), 1.0)
    if scale < 1.0:
        img = img.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.Resampling.LANCZOS)
    return img


def process_images(inventory: dict):
    image_exts = {".png", ".jpg", ".jpeg", ".webp"}
    count = 0

    # Pre-scan Colab BiRefNet alpha cutouts in assets_dropzone so we skip slow flood-fill on raw JPEGs!
    dropzone_dir = ROOT / "assets_dropzone"
    dropzone_png_keys = set()
    if dropzone_dir.exists():
        for dp in dropzone_dir.rglob("*.png"):
            if dp.is_file():
                dropzone_png_keys.add((dp.parent.name.lower(), dp.stem.lower()))

    for src_root in SOURCE_DIRS:
        if not src_root.exists():
            continue
        is_raw_dir = (src_root.name == "素材")
        for file_path in sorted(src_root.rglob("*")):
            if not file_path.is_file() or file_path.suffix.lower() not in image_exts:
                continue

            stem = file_path.stem.lower()
            parent_name = file_path.parent.name.lower()
            if is_raw_dir and stem.startswith(("ref_", "act_", "wpn_")) and (parent_name, stem) in dropzone_png_keys:
                continue

            try:
                with Image.open(file_path) as im:
                    # 1. VFX on black background
                    if stem.startswith("vfx_"):
                        out_path = ASSETS_DIR / "sprites" / "vfx" / f"{stem}.png"
                        out_path.parent.mkdir(parents=True, exist_ok=True)
                        processed = black_bg_to_alpha_vfx(im)
                        processed = processed.resize((512, 512), Image.Resampling.LANCZOS)
                        processed.save(out_path, "PNG", optimize=True)
                        inventory["images"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
                        count += 1

                    # 2. UI Kanji calligraphy
                    elif stem.startswith("ui_kanji"):
                        out_path = ASSETS_DIR / "ui" / f"{stem}.png"
                        out_path.parent.mkdir(parents=True, exist_ok=True)
                        processed = remove_white_bg_calligraphy(im)
                        processed = crop_and_resize_rgba(processed, max_dim=512, pad=16)
                        processed.save(out_path, "PNG", optimize=True)
                        inventory["images"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
                        count += 1

                    # 3. Full-bleed Title & CGs
                    elif stem.startswith("bg_") or stem.startswith("cg_"):
                        out_path = ASSETS_DIR / "cg" / f"{stem}.jpg"
                        out_path.parent.mkdir(parents=True, exist_ok=True)
                        processed = resize_rgb(im, max_w=1280, max_h=720)
                        processed.save(out_path, "JPEG", quality=88, optimize=True)
                        inventory["images"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
                        count += 1

                    # 4. Boss Cards (full-bleed portrait cards)
                    elif stem.startswith("boss_card_"):
                        slug = parent_name if parent_name in CHAR_SLUGS else "misc"
                        out_path = ASSETS_DIR / "sprites" / slug / f"{stem}.jpg"
                        out_path.parent.mkdir(parents=True, exist_ok=True)
                        processed = resize_rgb(im, max_w=768, max_h=960)
                        processed.save(out_path, "JPEG", quality=86, optimize=True)
                        inventory["images"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
                        count += 1

                    # 5. Character & Weapon Sprites (preserve existing alpha from Colab BiRefNet, else flood-fill white bg)
                    elif stem.startswith(("ref_", "act_", "wpn_")):
                        slug = parent_name if parent_name in CHAR_SLUGS else "misc"
                        out_path = ASSETS_DIR / "sprites" / slug / f"{stem}.png"
                        out_path.parent.mkdir(parents=True, exist_ok=True)
                        max_dim = 640 if stem.startswith("wpn_") else 960
                        has_real_alpha = (
                            file_path.suffix.lower() == ".png"
                            and "A" in im.getbands()
                            and int(np.array(im.getchannel("A")).min()) < 240
                        )
                        if has_real_alpha:
                            processed = im.convert("RGBA")
                        else:
                            processed = remove_white_bg_floodfill(im)
                        processed = crop_and_resize_rgba(processed, max_dim=max_dim, pad=10)
                        processed.save(out_path, "PNG", optimize=True)
                        inventory["images"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
                        count += 1

                    else:
                        out_path = ASSETS_DIR / "ui" / f"{stem}.png"
                        out_path.parent.mkdir(parents=True, exist_ok=True)
                        im.convert("RGBA").save(out_path, "PNG", optimize=True)
                        inventory["images"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
                        count += 1

            except Exception as e:
                print(f"[WARN] Failed to process {file_path}: {e}", file=sys.stderr)

    # Generate app icon from Hakimi sprite if available
    hakimi_ref = ASSETS_DIR / "sprites" / "hakimi" / "ref_hakimi_apose.png"
    icon_out = ASSETS_DIR / "ui" / "icon.png"
    if hakimi_ref.exists():
        with Image.open(hakimi_ref) as im:
            w, h = im.size
            crop_size = min(w, int(h * 0.48))
            left = max(0, (w - crop_size) // 2)
            icon_fg = im.crop((left, 0, left + crop_size, crop_size)).resize((256, 256), Image.Resampling.LANCZOS)
            bg = Image.new("RGBA", (256, 256), (16, 14, 34, 255))
            bg.alpha_composite(icon_fg)
            bg.save(icon_out, "PNG", optimize=True)
            inventory["images"].append(str(icon_out.relative_to(ROOT)).replace("\\", "/"))

    print(f"[sync_assets] Processed {count} images -> res://assets/")


def process_audio(inventory: dict):
    audio_exts = {".mp3", ".ogg", ".wav"}
    ffmpeg_bin = shutil.which("ffmpeg")
    count = 0

    for src_root in SOURCE_DIRS:
        if not src_root.exists():
            continue
        for file_path in sorted(src_root.rglob("*")):
            if not file_path.is_file() or file_path.suffix.lower() not in audio_exts:
                continue

            stem = file_path.stem.lower()
            is_bgm = stem.startswith("bgm_") or "music" in [p.lower() for p in file_path.parts]
            target_dir = ASSETS_DIR / "audio" / ("bgm" if is_bgm else "sfx")
            target_dir.mkdir(parents=True, exist_ok=True)

            if ffmpeg_bin:
                out_ext = ".ogg" if is_bgm else ".wav"
                out_path = target_dir / f"{stem}{out_ext}"
                target_peak = "-6dB" if is_bgm else "-1dB"
                cmd = [
                    ffmpeg_bin, "-y", "-i", str(file_path),
                    "-af", "silenceremove=start_periods=1:start_silence=0.05:start_threshold=-50dB,loudnorm=I=-16:TP=-1.5:LRA=11",
                ]
                if is_bgm:
                    cmd += ["-c:a", "libvorbis", "-b:a", "112k"]
                cmd.append(str(out_path))
                subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                inventory["audio"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
            else:
                out_path = target_dir / f"{stem}{file_path.suffix.lower()}"
                shutil.copy2(file_path, out_path)
                inventory["audio"].append(str(out_path.relative_to(ROOT)).replace("\\", "/"))
            count += 1

    mode = "ffmpeg normalized (.ogg)" if ffmpeg_bin else "direct copy (Godot 4.8 native .mp3)"
    print(f"[sync_assets] Synced {count} audio files ({mode}) -> res://assets/audio/")


def main():
    inventory = {"images": [], "audio": []}
    process_images(inventory)
    process_audio(inventory)

    inv_path = ASSETS_DIR / "licenses" / "asset_inventory.json"
    inv_path.parent.mkdir(parents=True, exist_ok=True)
    inv_path.write_text(json.dumps(inventory, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[sync_assets] Inventory saved -> {inv_path}")


if __name__ == "__main__":
    main()
