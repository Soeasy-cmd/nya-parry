#!/usr/bin/env python3
"""
NYA! PARRY - CC0 SFX Generator & License-Filtered Asset Pipeline
Strict License Policy:
  - Allowed: CC0-1.0, MIT, Apache-2.0
  - Rejected: NC (NonCommercial), Unknown/Missing license, Commercial game rips
Synthesizes a complete, zero-latency, Sekiro-style metallic parry & combat SFX pack
normalized to -1.0 dBFS with zero leading silence, and records every asset in
`assets/licenses/manifest.json`.
"""

import json
from datetime import datetime
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy import signal

ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
LIC_DIR = ROOT / "assets" / "licenses"
SR = 44100

ALLOWED_LICENSES = {"CC0-1.0", "MIT", "Apache-2.0"}


def normalize_db(samples: np.ndarray, target_db: float = -1.0) -> np.ndarray:
    peak = np.max(np.abs(samples))
    if peak < 1e-9:
        return samples
    target_amp = 10.0 ** (target_db / 20.0)
    return samples * (target_amp / peak)


def save_wav(name: str, samples: np.ndarray, desc: str, manifest_entries: list, target_db: float = -1.0):
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    # Trim any leading silence strictly so zero-latency playback is guaranteed
    samples = np.nan_to_num(samples)
    nz = np.where(np.abs(samples) > 1e-4)[0]
    if len(nz) > 0 and nz[0] > 0:
        samples = samples[nz[0]:]
    samples = normalize_db(samples, target_db)
    pcm16 = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    out_path = SFX_DIR / f"{name}.wav"
    wavfile.write(out_path, SR, pcm16)
    manifest_entries.append({
        "file": f"assets/audio/sfx/{name}.wav",
        "description": desc,
        "license": "CC0-1.0",
        "source": "Procedural DSP synthesis (scripts/fetch_assets.py)",
        "commercial_use": True,
        "peak_dbfs": target_db,
    })


def synth_parry_perfect(seed: int, base_freq: float) -> np.ndarray:
    """Crisp Sekiro-inspired metallic katana deflection: sharp spark transient + inharmonic steel ring + sub-bass punch."""
    rng = np.random.default_rng(seed)
    dur = 0.65
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)

    # 1. Sharp metallic spark transient (first 18ms)
    noise = rng.normal(0, 1, len(t))
    b, a = signal.butter(3, [2400 / (SR / 2), 11500 / (SR / 2)], btype="band")
    spark = signal.lfilter(b, a, noise) * np.exp(-t * 140.0) * 1.4

    # 2. Inharmonic katana steel overtones (iconic bright "TING!")
    ratios = [1.0, 1.52, 2.18, 2.91, 3.84, 5.12]
    amps = [1.0, 0.78, 0.62, 0.45, 0.30, 0.18]
    decays = [7.5, 9.2, 11.5, 14.0, 18.0, 22.0]
    ring = np.zeros_like(t)
    for r, amp, dec in zip(ratios, amps, decays):
        f = base_freq * r * (1.0 + 0.015 * np.exp(-t * 60.0))
        ring += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 2 * np.pi)) * np.exp(-t * dec)

    # 3. Low-end physical weight punch (85Hz -> 42Hz)
    sub_phase = 2 * np.pi * np.cumsum((42.0 + 95.0 * np.exp(-t * 35.0)) / SR)
    sub = np.sin(sub_phase) * np.exp(-t * 18.0) * 0.95

    mix = spark + ring * 0.85 + sub
    # Gentle saturation for punch
    return np.tanh(mix * 1.5)


def synth_guard_block(seed: int) -> np.ndarray:
    """Duller, heavier steel block (clearly distinct from perfect parry)."""
    rng = np.random.default_rng(seed)
    dur = 0.32
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.normal(0, 1, len(t))
    b, a = signal.butter(3, [600 / (SR / 2), 3400 / (SR / 2)], btype="band")
    clank = signal.lfilter(b, a, noise) * np.exp(-t * 32.0)

    ring = (
        np.sin(2 * np.pi * 420 * t) * np.exp(-t * 18.0) * 0.7
        + np.sin(2 * np.pi * 685 * t) * np.exp(-t * 22.0) * 0.5
        + np.sin(2 * np.pi * 1120 * t) * np.exp(-t * 28.0) * 0.3
    )
    thud = np.sin(2 * np.pi * 110 * t) * np.exp(-t * 25.0) * 0.9
    return np.tanh((clank + ring + thud) * 1.3)


def synth_sword_swing(seed: int, pitch_mul: float = 1.0) -> np.ndarray:
    """Fast airy katana whoosh."""
    rng = np.random.default_rng(seed)
    dur = 0.24
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.normal(0, 1, len(t))
    # Envelope peaking at 40ms
    env = np.sin(np.clip(t / dur, 0, 1) * np.pi) ** 1.6 * np.exp(-t * 5.0)
    b1, a1 = signal.butter(2, [500 * pitch_mul / (SR / 2), 3600 * pitch_mul / (SR / 2)], btype="band")
    whoosh = signal.lfilter(b1, a1, noise) * env
    # Subtle blade edge whistle
    whistle_f = (950 + 600 * np.exp(-t * 14.0)) * pitch_mul
    whistle = np.sin(2 * np.pi * np.cumsum(whistle_f / SR)) * env * 0.16
    return whoosh + whistle


def synth_hit_flesh(seed: int) -> np.ndarray:
    """Crisp blade cut + meaty impact."""
    rng = np.random.default_rng(seed)
    dur = 0.22
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.normal(0, 1, len(t))
    b, a = signal.butter(2, [900 / (SR / 2), 6200 / (SR / 2)], btype="band")
    slash = signal.lfilter(b, a, noise) * np.exp(-t * 36.0) * 0.9
    sub_f = 55.0 + 140.0 * np.exp(-t * 45.0)
    punch = np.sin(2 * np.pi * np.cumsum(sub_f / SR)) * np.exp(-t * 24.0) * 1.1
    return np.tanh((slash + punch) * 1.4)


def synth_player_hurt() -> np.ndarray:
    dur = 0.35
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    f1 = 150.0 * np.exp(-t * 4.5) + 45.0
    low = np.sin(2 * np.pi * np.cumsum(f1 / SR)) * np.exp(-t * 11.0)
    dissonance = (np.sin(2 * np.pi * 233 * t) + np.sin(2 * np.pi * 247 * t)) * np.exp(-t * 14.0) * 0.35
    return np.tanh((low + dissonance) * 1.5)


def synth_perilous_kanji() -> np.ndarray:
    """Dramatic Sekiro-style '危' warning sound: deep resonant metallic scrape + dark gong."""
    rng = np.random.default_rng(77)
    dur = 0.72
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    attack = 1.0 - np.exp(-t * 55.0)
    # Piercing dissonant high-mid biwa/metal shriek
    shriek = (
        np.sin(2 * np.pi * 622 * t) * 0.55
        + np.sin(2 * np.pi * 659 * t) * 0.55
        + np.sin(2 * np.pi * 1244 * t) * 0.32
    ) * attack * np.exp(-t * 4.2)
    # Deep warning gong
    gong = (
        np.sin(2 * np.pi * 110 * t) * 0.9
        + np.sin(2 * np.pi * 165 * t) * 0.45
        + np.sin(2 * np.pi * 231 * t) * 0.3
    ) * attack * np.exp(-t * 3.0)
    noise = rng.normal(0, 1, len(t))
    b, a = signal.butter(2, [1400 / (SR / 2), 4500 / (SR / 2)], btype="band")
    scrape = signal.lfilter(b, a, noise) * np.exp(-t * 16.0) * 0.45
    return np.tanh((shriek + gong + scrape) * 1.35)


def synth_glint_telegraph() -> np.ndarray:
    """High crystalline steel glint cue (audio anchor for parry timing)."""
    dur = 0.24
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    tone = (
        np.sin(2 * np.pi * 2637 * t) * np.exp(-t * 16.0) * 0.7
        + np.sin(2 * np.pi * 3951 * t) * np.exp(-t * 22.0) * 0.45
        + np.sin(2 * np.pi * 5274 * t) * np.exp(-t * 28.0) * 0.25
    )
    return tone


def synth_dodge_whoosh() -> np.ndarray:
    rng = np.random.default_rng(19)
    dur = 0.20
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.normal(0, 1, len(t))
    b, a = signal.butter(2, [350 / (SR / 2), 2200 / (SR / 2)], btype="band")
    env = np.sin(np.pi * t / dur) ** 1.3 * np.exp(-t * 4.0)
    return signal.lfilter(b, a, noise) * env


def synth_stomp_kick() -> np.ndarray:
    """Heavy Mario/Sekiro head-stomp posture-crush impact."""
    dur = 0.30
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    f = 48.0 + 180.0 * np.exp(-t * 32.0)
    kick = np.sin(2 * np.pi * np.cumsum(f / SR)) * np.exp(-t * 14.0) * 1.2
    crack = np.sin(2 * np.pi * 920 * t) * np.exp(-t * 38.0) * 0.45
    return np.tanh((kick + crack) * 1.5)


def synth_heal_drink() -> np.ndarray:
    """Sparkling starlight flask chime."""
    dur = 0.65
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    notes = [(523.25, 0.0), (659.25, 0.08), (783.99, 0.16), (1046.5, 0.24)]
    out = np.zeros_like(t)
    for freq, start in notes:
        dt = np.maximum(0.0, t - start)
        mask = t >= start
        out += mask * (np.sin(2 * np.pi * freq * dt) + 0.3 * np.sin(4 * np.pi * freq * dt)) * np.exp(-dt * 6.5) * 0.45
    return out


def synth_posture_break() -> np.ndarray:
    """Resonant posture-shatter boom."""
    rng = np.random.default_rng(99)
    dur = 0.85
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    boom_f = 38.0 + 110.0 * np.exp(-t * 18.0)
    boom = np.sin(2 * np.pi * np.cumsum(boom_f / SR)) * np.exp(-t * 4.5) * 1.3
    ring = (
        np.sin(2 * np.pi * 880 * t) * 0.5
        + np.sin(2 * np.pi * 1318 * t) * 0.35
        + np.sin(2 * np.pi * 1760 * t) * 0.25
    ) * np.exp(-t * 4.0)
    noise = rng.normal(0, 1, len(t))
    b, a = signal.butter(2, [1800 / (SR / 2), 9000 / (SR / 2)], btype="band")
    shatter = signal.lfilter(b, a, noise) * np.exp(-t * 12.0) * 0.6
    return np.tanh((boom + ring + shatter) * 1.4)


def synth_deathblow() -> np.ndarray:
    """Massive katana execution impact."""
    rng = np.random.default_rng(108)
    dur = 1.05
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    sub_f = 34.0 + 150.0 * np.exp(-t * 22.0)
    sub = np.sin(2 * np.pi * np.cumsum(sub_f / SR)) * np.exp(-t * 3.2) * 1.4
    blade = (
        np.sin(2 * np.pi * 1560 * t) * 0.65
        + np.sin(2 * np.pi * 2340 * t) * 0.45
        + np.sin(2 * np.pi * 3420 * t) * 0.30
    ) * np.exp(-t * 5.0)
    noise = rng.normal(0, 1, len(t))
    b, a = signal.butter(2, [1000 / (SR / 2), 8500 / (SR / 2)], btype="band")
    burst = signal.lfilter(b, a, noise) * np.exp(-t * 15.0) * 1.0
    return np.tanh((sub + blade + burst) * 1.6)


def synth_phase_transition() -> np.ndarray:
    """Dark ominous phase-2 awakening shockwave."""
    dur = 1.35
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    f = 42.0 + 85.0 * np.exp(-t * 2.5)
    drone = (np.sin(2 * np.pi * np.cumsum(f / SR)) + 0.5 * np.sin(2 * np.pi * 126 * t)) * np.exp(-t * 1.8)
    shriek = (np.sin(2 * np.pi * 554 * t) + np.sin(2 * np.pi * 587 * t)) * np.exp(-t * 2.8) * 0.4
    return np.tanh((drone + shriek) * 1.5)


def synth_ui_click(freq: float = 820.0) -> np.ndarray:
    dur = 0.08
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    return (np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(2 * np.pi * freq * 2.1 * t)) * np.exp(-t * 55.0)


def main():
    manifest_entries = []

    save_wav("parry_perfect_01", synth_parry_perfect(1, 1680.0), "Perfect parry metallic katana ring var 1", manifest_entries)
    save_wav("parry_perfect_02", synth_parry_perfect(2, 1810.0), "Perfect parry metallic katana ring var 2", manifest_entries)
    save_wav("parry_perfect_03", synth_parry_perfect(3, 1590.0), "Perfect parry metallic katana ring var 3", manifest_entries)
    save_wav("guard_block_01", synth_guard_block(11), "Normal guard iron block var 1", manifest_entries)
    save_wav("guard_block_02", synth_guard_block(12), "Normal guard iron block var 2", manifest_entries)
    save_wav("sword_swing_01", synth_sword_swing(21, 1.0), "Katana light swing 1", manifest_entries)
    save_wav("sword_swing_02", synth_sword_swing(22, 1.15), "Katana light swing 2", manifest_entries)
    save_wav("sword_swing_03", synth_sword_swing(23, 0.88), "Katana heavy finisher swing 3", manifest_entries)
    save_wav("hit_flesh_01", synth_hit_flesh(31), "Sword hit connect var 1", manifest_entries)
    save_wav("hit_flesh_02", synth_hit_flesh(32), "Sword hit connect var 2", manifest_entries)
    save_wav("player_hurt", synth_player_hurt(), "Player damage impact", manifest_entries)
    save_wav("perilous_kanji", synth_perilous_kanji(), "Perilous kanji warning gong", manifest_entries)
    save_wav("glint_telegraph", synth_glint_telegraph(), "Weapon glint parry timing anchor", manifest_entries)
    save_wav("dodge_whoosh", synth_dodge_whoosh(), "Directional dodge dash whoosh", manifest_entries)
    save_wav("stomp_kick", synth_stomp_kick(), "Mid-air head stomp posture impact", manifest_entries)
    save_wav("heal_drink", synth_heal_drink(), "Starlight flask heal chime", manifest_entries)
    save_wav("posture_break", synth_posture_break(), "Boss posture break shatter", manifest_entries)
    save_wav("deathblow_execute", synth_deathblow(), "Deathblow execution strike", manifest_entries)
    save_wav("phase_transition", synth_phase_transition(), "Boss phase 2 dark awakening", manifest_entries)
    save_wav("ui_click", synth_ui_click(780.0), "UI hover/click", manifest_entries)
    save_wav("ui_confirm", synth_ui_click(1120.0), "UI confirm chime", manifest_entries)

    # License allowlist hard verification
    for entry in manifest_entries:
        assert entry["license"] in ALLOWED_LICENSES, f"Rejected non-whitelisted license: {entry}"

    LIC_DIR.mkdir(parents=True, exist_ok=True)
    manifest = {
        "project": "NYA! PARRY",
        "generated_at": datetime.now().isoformat(timespec="seconds"),
        "license_policy": {
            "allowed": sorted(ALLOWED_LICENSES),
            "rejected": ["CC-BY-NC", "NC", "All Rights Reserved", "Unknown", "Commercial Game Rips"],
        },
        "assets": manifest_entries,
    }
    (LIC_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")

    checklist = """# 人工勾选清单（可选外部 CC0 实录音效升级包）

当前工程已通过 `scripts/fetch_assets.py` 自动合成全套 21 条 **CC0-1.0** 零延迟战斗音效（含 3 组完美弹反打铁、普通格挡、挥刀、危字警告、闪避、踩头、架势崩坏、忍杀处决、二阶段觉醒），无需人工登录即可直接商用和打包上线。

如后续想把部分音效替换为真人实录金属兵器音效，可手动登录以下免费 CC0 站下载后放入 `assets_dropzone/` 再运行 `scripts/sync_assets.py`（注意严格勾选 **CC0 1.0** 过滤器，切勿下载带 NC 协议的文件）：

- [ ] Freesound.org（筛选 License: Creative Commons 0）：搜索 `sword clash metal` / `katana parry`
- [ ] Kenney.nl Impact Sounds（CC0 1.0，免登录直下）：金属碰撞与受击补充包
- [ ] OpenGameArt.org（筛选 CC0）：搜索 `sword swing whoosh`
"""
    (LIC_DIR / "人工勾选清单.md").write_text(checklist, encoding="utf-8")
    print(f"[fetch_assets] Generated {len(manifest_entries)} CC0-1.0 SFX files + manifest.json")


if __name__ == "__main__":
    main()
