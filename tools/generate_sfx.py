#!/usr/bin/env python3
"""Procedural WAV SFX generator for Hope for the Future 3D."""

from pathlib import Path
import wave
import numpy as np

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "audio" / "sfx"
BGM_DIR = Path(__file__).resolve().parent.parent / "assets" / "audio" / "bgm"
OUT_DIR.mkdir(parents=True, exist_ok=True)
BGM_DIR.mkdir(parents=True, exist_ok=True)
SR = 44100


def write_wav_path(path: Path, samples: np.ndarray, gain: float = 0.85) -> None:
    peak = np.max(np.abs(samples))
    if peak > 0:
        samples = samples / peak * gain
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def write_wav(name: str, samples: np.ndarray) -> None:
    write_wav_path(OUT_DIR / name, samples, 0.85)


def make_slash(rng: np.random.Generator) -> None:
    dur = 0.16
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    # Simple moving-average smoothing + difference for bandpassed swoosh
    kernel = np.ones(18) / 18.0
    smooth = np.convolve(noise, kernel, mode="same")
    swoosh = noise - smooth * 0.7
    env = np.sin(np.pi * t / dur) ** 1.6 * np.exp(-8.0 * t)
    metal = np.sin(2 * np.pi * (920 - 420 * t / dur) * t) * 0.18
    write_wav("sfx_slash.wav", swoosh * env * 0.7 + metal * env)


def make_cleave(rng: np.random.Generator) -> None:
    dur = 0.34
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    env = np.exp(-5.5 * t) * np.minimum(1.0, t / 0.015)
    bass = np.sin(2 * np.pi * (190 - 110 * t / dur) * t) * 0.65
    arcane = (
        np.sin(2 * np.pi * 660 * t) * 0.28
        + np.sin(2 * np.pi * 990 * t) * 0.22
        + np.sin(2 * np.pi * 1320 * t) * 0.14
    ) * np.exp(-7.0 * t)
    write_wav("sfx_cleave.wav", (noise * 0.35 + bass) * env + arcane)


def make_hit(rng: np.random.Generator) -> None:
    dur = 0.13
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    thump = np.sin(2 * np.pi * (170 * np.exp(-16 * t) + 55) * t) * np.exp(-20 * t)
    clink = np.sin(2 * np.pi * 1150 * t) * np.exp(-32 * t) * 0.35
    grit = rng.standard_normal(len(t)) * np.exp(-35 * t) * 0.3
    write_wav("sfx_hit.wav", thump + clink + grit)


def make_crit(rng: np.random.Generator) -> None:
    dur = 0.24
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    punch = np.sin(2 * np.pi * (220 * np.exp(-14 * t) + 60) * t) * np.exp(-14 * t)
    clang = (np.sin(2 * np.pi * 880 * t) + 0.6 * np.sin(2 * np.pi * 1420 * t)) * np.exp(-12 * t) * 0.45
    spark = rng.standard_normal(len(t)) * np.exp(-26 * t) * 0.25
    write_wav("sfx_crit.wav", punch + clang + spark)


def make_dash(rng: np.random.Generator) -> None:
    dur = 0.14
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.standard_normal(len(t))
    kernel = np.ones(24) / 24.0
    low = np.convolve(noise, kernel, mode="same")
    env = np.sin(np.pi * t / dur) * np.exp(-6.0 * t)
    write_wav("sfx_dash.wav", (low * 0.7 + noise * 0.2) * env)


def make_enemy_die(rng: np.random.Generator) -> None:
    dur = 0.25
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    freq = 280 * np.exp(-5.0 * t) + 55
    tone = np.sin(2 * np.pi * freq * t) * np.exp(-9.0 * t) * 0.6
    crumble = rng.standard_normal(len(t)) * np.exp(-14.0 * t) * 0.45
    write_wav("sfx_enemy_die.wav", tone + crumble)


def make_phase_shift() -> None:
    dur = 0.68
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.minimum(1.0, t / 0.03) * np.exp(-4.2 * t)
    bell = (
        np.sin(2 * np.pi * 392.0 * t) * 0.50
        + np.sin(2 * np.pi * 587.33 * t) * 0.35
        + np.sin(2 * np.pi * 783.99 * t) * 0.20
    )
    write_wav("sfx_phase_shift.wav", bell * env)


def make_build_tick(rng: np.random.Generator) -> None:
    dur = 0.07
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.exp(-42.0 * t)
    tone = np.sin(2 * np.pi * 520.0 * t) * 0.45 + np.sin(2 * np.pi * 240.0 * t) * 0.35
    click = rng.standard_normal(len(t)) * 0.18
    write_wav("sfx_build_tick.wav", (tone + click) * env)


def make_build_complete() -> None:
    dur = 0.42
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env1 = np.exp(-10.0 * t)
    s1 = (np.sin(2 * np.pi * 293.66 * t) + 0.5 * np.sin(2 * np.pi * 440.0 * t)) * env1
    t2 = np.maximum(0.0, t - 0.10)
    mask2 = (t >= 0.10).astype(np.float64)
    env2 = np.exp(-8.0 * t2) * mask2
    s2 = (np.sin(2 * np.pi * 440.0 * t2) + 0.6 * np.sin(2 * np.pi * 587.33 * t2)) * env2
    write_wav("sfx_build_complete.wav", s1 + s2)


def make_coin() -> None:
    dur = 0.24
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.exp(-13.0 * t)
    s1 = np.where(t < 0.06, np.sin(2 * np.pi * 987.77 * t), np.sin(2 * np.pi * 1318.51 * t))
    write_wav("sfx_coin.wav", s1 * env)


def make_arrow(rng: np.random.Generator) -> None:
    dur = 0.12
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.sin(np.pi * t / dur) * np.exp(-11.0 * t)
    twang = np.sin(2 * np.pi * (480 - 220 * t / dur) * t) * 0.45
    air = rng.standard_normal(len(t)) * 0.35
    write_wav("sfx_arrow.wav", (twang + air) * env)


def make_lightning(rng: np.random.Generator) -> None:
    dur = 0.30
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.exp(-10.5 * t)
    zap = np.sin(2 * np.pi * (1450 * np.exp(-6.0 * t) + 180) * t) * 0.55
    crackle = rng.standard_normal(len(t)) * 0.45
    write_wav("sfx_lightning.wav", (zap + crackle) * env)


def make_wall_hit(rng: np.random.Generator) -> None:
    dur = 0.13
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.exp(-26.0 * t)
    thud = np.sin(2 * np.pi * (135 * np.exp(-12.0 * t) + 45) * t) * 0.75
    splinter = rng.standard_normal(len(t)) * 0.25
    write_wav("sfx_wall_hit.wav", (thud + splinter) * env)


def make_wall_break(rng: np.random.Generator) -> None:
    dur = 0.38
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.exp(-6.5 * t)
    rumble = np.sin(2 * np.pi * (95 * np.exp(-4.0 * t) + 32) * t) * 0.65
    crash = rng.standard_normal(len(t)) * 0.45 * np.exp(-9.0 * t)
    write_wav("sfx_wall_break.wav", rumble * env + crash)


def make_relic_pickup() -> None:
    dur = 0.52
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    notes = [523.25, 659.25, 783.99, 1046.50]
    out = np.zeros_like(t)
    for i, freq in enumerate(notes):
        t0 = i * 0.08
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float64)
        out += np.sin(2 * np.pi * freq * dt) * np.exp(-7.5 * dt) * m
    write_wav("sfx_relic_pickup.wav", out)


def make_portal_charge() -> None:
    dur = 0.62
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.sin(np.pi * t / dur)
    chime = (
        np.sin(2 * np.pi * (330 + 330 * t / dur) * t) * 0.45
        + np.sin(2 * np.pi * 659.25 * t) * 0.35
        + np.sin(2 * np.pi * 987.77 * t) * 0.25
    )
    write_wav("sfx_portal_charge.wav", chime * env)


def make_victory() -> None:
    dur = 1.15
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    fanfare = [(293.66, 0.0), (440.0, 0.14), (587.33, 0.28), (739.99, 0.44), (880.0, 0.60)]
    out = np.zeros_like(t)
    for freq, t0 in fanfare:
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float64)
        out += (np.sin(2 * np.pi * freq * dt) + 0.35 * np.sin(4 * np.pi * freq * dt)) * np.exp(-3.8 * dt) * m
    write_wav("sfx_victory.wav", out)


def make_defeat() -> None:
    dur = 0.95
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    notes = [(293.66, 0.0), (261.63, 0.22), (220.0, 0.44), (174.61, 0.66)]
    out = np.zeros_like(t)
    for freq, t0 in notes:
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float64)
        out += np.sin(2 * np.pi * freq * dt) * np.exp(-4.2 * dt) * m
    write_wav("sfx_defeat.wav", out)


def make_boss_slam(rng: np.random.Generator) -> None:
    dur = 0.48
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    sub = np.sin(2 * np.pi * (120 * np.exp(-7.0 * t) + 38) * t) * np.exp(-6.0 * t)
    shock = rng.standard_normal(len(t)) * np.exp(-11.0 * t) * 0.5
    write_wav("sfx_boss_slam.wav", sub + shock)


def make_chop_wood(rng: np.random.Generator) -> None:
    dur = 0.16
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    thud = np.sin(2 * np.pi * (185 * np.exp(-14.0 * t) + 65) * t) * np.exp(-22.0 * t) * 0.75
    snap = rng.standard_normal(len(t)) * np.exp(-34.0 * np.maximum(0.0, t - 0.015)) * 0.38
    write_wav("sfx_chop_wood.wav", thud + snap)


def make_mine_stone(rng: np.random.Generator) -> None:
    dur = 0.18
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    clink = (
        np.sin(2 * np.pi * 1760 * t) * 0.45
        + np.sin(2 * np.pi * 2420 * t) * 0.30
    ) * np.exp(-24.0 * t)
    crunch = rng.standard_normal(len(t)) * np.exp(-22.0 * t) * 0.35
    write_wav("sfx_mine_stone.wav", clink + crunch)


def make_tree_fall(rng: np.random.Generator) -> None:
    dur = 0.58
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    creak = np.sin(2 * np.pi * (240 - 150 * t / dur) * t) * np.sin(2 * np.pi * 18 * t) * np.exp(-4.5 * t) * 0.40
    t_hit = np.maximum(0.0, t - 0.34)
    hit_mask = (t >= 0.34).astype(np.float64)
    thump = (
        np.sin(2 * np.pi * (88 * np.exp(-9.0 * t_hit) + 34) * t_hit) * 0.75
        + rng.standard_normal(len(t)) * 0.35
    ) * np.exp(-11.0 * t_hit) * hit_mask
    write_wav("sfx_tree_fall.wav", creak + thump)


def make_hammer(rng: np.random.Generator) -> None:
    dur = 0.11
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.exp(-34.0 * t)
    tok = np.sin(2 * np.pi * 640 * t) * 0.45 + np.sin(2 * np.pi * 310 * t) * 0.42
    tap = rng.standard_normal(len(t)) * 0.25
    write_wav("sfx_hammer.wav", (tok + tap) * env)


def make_pickup() -> None:
    dur = 0.18
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    env = np.exp(-16.0 * t)
    freq = np.where(t < 0.055, 659.25, 880.0)
    write_wav("sfx_pickup.wav", np.sin(2 * np.pi * freq * t) * env * 0.85)


def make_fireball(rng: np.random.Generator) -> None:
    dur = 0.34
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    whoosh = rng.standard_normal(len(t)) * np.sin(np.pi * t / dur) * np.exp(-5.0 * t) * 0.60
    boom = np.sin(2 * np.pi * (140 * np.exp(-7.0 * t) + 50) * t) * np.exp(-8.5 * t) * 0.55
    write_wav("sfx_fireball.wav", whoosh + boom)


def make_frost_nova(rng: np.random.Generator) -> None:
    dur = 0.42
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    shimmer = (
        np.sin(2 * np.pi * 1318.5 * t) * 0.35
        + np.sin(2 * np.pi * 1760.0 * t) * 0.28
        + np.sin(2 * np.pi * 2349.3 * t) * 0.20
    ) * np.exp(-7.0 * t)
    crack = rng.standard_normal(len(t)) * np.exp(-14.0 * t) * 0.38
    write_wav("sfx_frost_nova.wav", shimmer + crack)


def make_meteor(rng: np.random.Generator) -> None:
    dur = 0.52
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    sub = np.sin(2 * np.pi * (110 * np.exp(-6.5 * t) + 32) * t) * np.exp(-5.5 * t) * 0.75
    roar = rng.standard_normal(len(t)) * np.exp(-7.5 * t) * 0.55
    write_wav("sfx_meteor.wav", sub + roar)


def make_poison(rng: np.random.Generator) -> None:
    dur = 0.36
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    hiss = rng.standard_normal(len(t)) * np.exp(-7.0 * t) * 0.48
    bubble = np.sin(2 * np.pi * (380 + 260 * np.sin(2 * np.pi * 18 * t)) * t) * np.exp(-8.5 * t) * 0.35
    write_wav("sfx_poison.wav", hiss + bubble)


def make_shadow_dash(rng: np.random.Generator) -> None:
    dur = 0.24
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    sweep = np.sin(2 * np.pi * (780 * np.exp(-9.0 * t) + 180) * t) * np.exp(-12.0 * t) * 0.50
    hiss = rng.standard_normal(len(t)) * np.exp(-15.0 * t) * 0.40
    write_wav("sfx_shadow_dash.wav", sweep + hiss)


def make_trap_snap(rng: np.random.Generator) -> None:
    dur = 0.22
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    clank = (np.sin(2 * np.pi * 1120 * t) + 0.6 * np.sin(2 * np.pi * 540 * t)) * np.exp(-20.0 * t) * 0.65
    spark = rng.standard_normal(len(t)) * np.exp(-24.0 * t) * 0.35
    write_wav("sfx_trap_snap.wav", clank + spark)


def make_falcon() -> None:
    dur = 0.36
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    freq = 1950 - 950 * (t / dur) + 140 * np.sin(2 * np.pi * 24 * t)
    cry = np.sin(2 * np.pi * freq * t) * np.sin(np.pi * t / dur) * np.exp(-4.0 * t)
    write_wav("sfx_falcon.wav", cry * 0.75)


def make_shield_bash(rng: np.random.Generator) -> None:
    dur = 0.24
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    thud = np.sin(2 * np.pi * (160 * np.exp(-10.0 * t) + 58) * t) * np.exp(-14.0 * t) * 0.70
    clang = np.sin(2 * np.pi * 880 * t) * np.exp(-18.0 * t) * 0.35
    noise = rng.standard_normal(len(t)) * np.exp(-20.0 * t) * 0.25
    write_wav("sfx_shield_bash.wav", thud + clang + noise)


def make_bgm_tracks() -> None:
    """Seamless 16s looping pastoral Day (D-Dorian) & tense Night (D-Phrygian) tracks."""
    dur = 16.0
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)

    # Day BGM: warm D-Dorian lute arpeggio + soft fifth drone (zero click at wrap via harmonic integer Hz / smooth env)
    day_drone = (
        np.sin(2 * np.pi * 73.416 * t) * 0.16
        + np.sin(2 * np.pi * 110.0 * t) * 0.10
    )
    day_scale = [293.66, 329.63, 349.23, 392.00, 440.00, 493.88, 523.25, 587.33]
    day_pattern = [0, 2, 4, 2, 5, 4, 3, 1, 0, 2, 4, 7, 5, 4, 2, 1] * 2
    day_arp = np.zeros_like(t)
    step_d = dur / len(day_pattern)
    for i, idx in enumerate(day_pattern):
        t0 = i * step_d
        dt = t - t0
        mask = (dt >= 0.0) & (dt < step_d * 1.4)
        freq = day_scale[idx]
        pluck = (np.sin(2 * np.pi * freq * dt) + 0.25 * np.sin(4 * np.pi * freq * dt)) * np.exp(-4.5 * np.maximum(0.0, dt))
        day_arp += np.where(mask, pluck, 0.0) * 0.22
    write_wav_path(BGM_DIR / "bgm_day.wav", day_drone + day_arp, gain=0.45)

    # Night BGM: dark D-Phrygian drone + tense low war pulse
    night_drone = (
        np.sin(2 * np.pi * 73.416 * t) * 0.22
        + np.sin(2 * np.pi * 77.782 * t) * 0.08
        + np.sin(2 * np.pi * 110.0 * t) * 0.12
    )
    night_scale = [293.66, 311.13, 349.23, 392.00, 440.00, 466.16]
    night_pattern = [0, 1, 4, 2, 0, 5, 4, 1] * 4
    night_arp = np.zeros_like(t)
    step_n = dur / len(night_pattern)
    for i, idx in enumerate(night_pattern):
        t0 = i * step_n
        dt = t - t0
        mask = (dt >= 0.0) & (dt < step_n * 1.2)
        freq = night_scale[idx]
        tone = np.sin(2 * np.pi * freq * dt) * np.exp(-5.5 * np.maximum(0.0, dt))
        drum = np.sin(2 * np.pi * 58.0 * np.maximum(0.0, dt)) * np.exp(-14.0 * np.maximum(0.0, dt)) if (i % 2 == 0) else 0.0
        night_arp += np.where(mask, tone * 0.18 + drum * 0.24, 0.0)
    write_wav_path(BGM_DIR / "bgm_night.wav", night_drone + night_arp, gain=0.50)


def main() -> None:
    rng = np.random.default_rng(101)
    make_slash(rng)
    make_cleave(rng)
    make_hit(rng)
    make_crit(rng)
    make_dash(rng)
    make_enemy_die(rng)
    make_phase_shift()
    make_build_tick(rng)
    make_build_complete()
    make_coin()
    make_arrow(rng)
    make_lightning(rng)
    make_wall_hit(rng)
    make_wall_break(rng)
    make_relic_pickup()
    make_portal_charge()
    make_victory()
    make_defeat()
    make_boss_slam(rng)
    make_chop_wood(rng)
    make_mine_stone(rng)
    make_tree_fall(rng)
    make_hammer(rng)
    make_pickup()
    make_fireball(rng)
    make_frost_nova(rng)
    make_meteor(rng)
    make_poison(rng)
    make_shadow_dash(rng)
    make_trap_snap(rng)
    make_falcon()
    make_shield_bash(rng)
    make_bgm_tracks()
    print(f"Generated {len(list(OUT_DIR.glob('*.wav')))} SFX files and {len(list(BGM_DIR.glob('*.wav')))} BGM tracks.")


if __name__ == "__main__":
    main()
