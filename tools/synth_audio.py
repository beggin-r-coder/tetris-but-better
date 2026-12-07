#!/usr/bin/env python3
"""GRAVITY//SHIFT procedural audio synthesiser.

Renders every sound effect and the five adaptive music layers as WAV files in
assets/audio/. All audio is original and generated from code; re-running the
script reproduces the files exactly (fixed random seeds).

    python3 tools/synth_audio.py

Music layers share tempo, key and length so they stay phase-locked when the
game starts them on the same frame and crossfades between them.
"""
import os
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(1977)


# ---------------------------------------------------------------- helpers
def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env_ad(n, attack, decay, curve=4.0):
    a = int(attack * SR)
    e = np.ones(n)
    if a > 0:
        e[:a] = np.linspace(0, 1, a)
    rest = n - a
    if rest > 0:
        e[a:] = np.exp(-np.linspace(0, curve, rest)) if decay is None else np.exp(-np.arange(rest) / (decay * SR))
    return e


def sine(freq, dur, phase=0.0):
    t = t_axis(dur)
    if np.isscalar(freq):
        return np.sin(2 * np.pi * freq * t + phase)
    return np.sin(2 * np.pi * np.cumsum(freq) / SR + phase)


def sweep(f0, f1, dur, exp=True):
    n = int(dur * SR)
    if exp:
        return f0 * (f1 / f0) ** np.linspace(0, 1, n)
    return np.linspace(f0, f1, n)


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def onepole_lp(x, cutoff):
    """One-pole low-pass; cutoff may be an array."""
    y = np.zeros_like(x)
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1 - np.exp(-2 * np.pi * c / SR)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def svf_bandpass(x, freq, q=4.0):
    """Chamberlin state-variable band-pass (scalar freq)."""
    f = 2 * np.sin(np.pi * freq / SR)
    damp = 1.0 / q
    low = band = 0.0
    y = np.zeros_like(x)
    for i in range(len(x)):
        low += f * band
        high = x[i] - low - damp * band
        band += f * high
        y[i] = band
    return y


def hp(x, cutoff):
    return x - onepole_lp(x, cutoff)


def bell(freq, dur, partials=((1, 1), (2.76, 0.5), (5.4, 0.25), (8.93, 0.12)), decay=0.5):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for ratio, amp in partials:
        out += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * ratio / decay)
    return out


def pad_to(x, n):
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def mix(*parts):
    n = max(len(p) for p in parts)
    return sum(pad_to(p, n) for p in parts)


def at(buf, x, start_s, gain=1.0):
    s = int(start_s * SR)
    e = min(len(buf), s + len(x))
    if e > s:
        buf[s:e] += x[: e - s] * gain


def echo(x, delay, feedback, mix_amt, taps=5):
    out = x.copy()
    d = int(delay * SR)
    g = mix_amt
    for i in range(1, taps + 1):
        shifted = np.zeros_like(x)
        if d * i < len(x):
            shifted[d * i:] = x[: len(x) - d * i]
        out += shifted * g
        g *= feedback
    return out


def normalize(x, peak=0.89):
    m = np.max(np.abs(x))
    return x if m < 1e-9 else x * (peak / m)


def fade_edges(x, fin=0.002, fout=0.01):
    a, b = int(fin * SR), int(fout * SR)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def save(name, x, peak=0.89):
    x = normalize(np.asarray(x, dtype=float), peak)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


# ---------------------------------------------------------------- SFX
def sfx():
    # Movement: soft precise tick.
    t = t_axis(0.045)
    x = np.sin(2 * np.pi * 2100 * t) * np.exp(-t * 140) * 0.6 + np.sin(2 * np.pi * 900 * t) * np.exp(-t * 90) * 0.4
    save("move", fade_edges(x), 0.45)

    # Rotation: short upward glassy blip.
    f = sweep(700, 1250, 0.07)
    x = mix(sine(f, 0.07) * env_ad(len(f), 0.002, 0.03), bell(1800, 0.09, decay=0.06) * 0.25)
    save("rotate", fade_edges(x), 0.5)

    # Blocked rotation / move: muted dull knock.
    t = t_axis(0.08)
    x = np.sin(2 * np.pi * 170 * t) * np.exp(-t * 60) + onepole_lp(noise(0.08), 900) * np.exp(-t * 80) * 0.6
    save("blocked", fade_edges(x), 0.45)

    # Hold: airy swap whoosh with a tonal tail.
    n = noise(0.22)
    x = onepole_lp(n, sweep(400, 3000, 0.22)) * env_ad(len(n), 0.06, 0.06) + bell(1320, 0.22, decay=0.12) * 0.3
    save("hold", fade_edges(x), 0.55)

    # Landing: soft tactile thump.
    t = t_axis(0.12)
    x = np.sin(2 * np.pi * sweep(160, 90, 0.12) .cumsum() / SR) * np.exp(-t * 35)
    x += onepole_lp(noise(0.12), 2500) * np.exp(-t * 120) * 0.35
    save("land", fade_edges(x), 0.6)

    # Hard drop: punchy impact with a sub drop and a bright transient.
    t = t_axis(0.32)
    body = np.sin(2 * np.pi * np.cumsum(sweep(240, 48, 0.32)) / SR) * np.exp(-t * 11)
    click = hp(noise(0.32), 3000) * np.exp(-t * 160) * 0.7
    crack = svf_bandpass(noise(0.32), 1400, 3) * np.exp(-t * 45) * 0.5
    save("hard_drop", fade_edges(body + click + crack), 0.9)

    # Line clears: glass shatter layered with bells; richer per tier.
    base_notes = [76, 79, 83, 88]
    for tier in range(1, 5):
        dur = 0.55 + tier * 0.12
        t = t_axis(dur)
        shards = np.zeros_like(t)
        for k in range(6 + tier * 5):
            start = rng.uniform(0, 0.12 + tier * 0.03)
            f0 = rng.uniform(2500, 7000)
            seg = svf_bandpass(noise(0.12), f0, 12) * np.exp(-t_axis(0.12) * rng.uniform(30, 60))
            at(shards, seg, start, rng.uniform(0.3, 0.8))
        tone = np.zeros_like(t)
        for i in range(tier):
            at(tone, bell(midi(base_notes[i]), dur, decay=0.35), i * 0.045, 0.6)
        swoosh = onepole_lp(noise(dur), sweep(6000, 500, dur)) * np.exp(-t * 9) * 0.25 * tier
        save(f"line_{tier}", fade_edges(echo(shards * 0.7 + tone + swoosh, 0.09, 0.4, 0.25)), 0.85)

    # Combo: quick ascending chime triad.
    buf = np.zeros(int(0.5 * SR))
    for i, n in enumerate([84, 88, 91]):
        at(buf, bell(midi(n), 0.4, decay=0.15), i * 0.05, 0.7)
    save("combo", fade_edges(echo(buf, 0.07, 0.35, 0.3)), 0.7)

    # Gravity shift: the signature sound. Deep FM bass sweep + rising air.
    dur = 1.1
    t = t_axis(dur)
    fb = np.concatenate([sweep(38, 95, 0.45), sweep(95, 42, dur - 0.45)])[: len(t)]
    mod = np.sin(2 * np.pi * np.cumsum(fb * 2.0) / SR) * 2.2 * np.exp(-t * 2.5)
    bass = np.sin(2 * np.pi * np.cumsum(fb) / SR + mod) * env_ad(len(t), 0.05, 0.45)
    air = onepole_lp(noise(dur), np.concatenate([sweep(200, 5000, 0.45), sweep(5000, 300, dur - 0.45)])[: len(t)])
    air *= np.concatenate([np.linspace(0, 1, int(0.45 * SR)), np.exp(-np.linspace(0, 5, len(t) - int(0.45 * SR)))])
    impact = np.zeros_like(t)
    at(impact, np.sin(2 * np.pi * np.cumsum(sweep(120, 40, 0.35)) / SR) * np.exp(-t_axis(0.35) * 9), 0.45, 1.0)
    shimmer = np.zeros_like(t)
    at(shimmer, bell(midi(86), 0.6, decay=0.3), 0.45, 0.25)
    save("gravity_shift", fade_edges(bass * 0.9 + air * 0.35 + impact * 0.8 + shimmer), 0.95)

    # Shift warning: soft double pulse.
    buf = np.zeros(int(0.35 * SR))
    for i in range(2):
        tt = t_axis(0.12)
        at(buf, np.sin(2 * np.pi * 330 * tt) * np.exp(-tt * 30) + np.sin(2 * np.pi * 660 * tt) * np.exp(-tt * 40) * 0.3, i * 0.14)
    save("shift_warn", fade_edges(buf), 0.4)

    # Cascade: shimmering ascending sparkle.
    buf = np.zeros(int(0.9 * SR))
    for i, n in enumerate([79, 83, 86, 91, 95, 98]):
        at(buf, bell(midi(n), 0.5, decay=0.18), i * 0.045, 0.5)
    buf += onepole_lp(noise(0.9), 4000) * np.exp(-t_axis(0.9) * 6) * 0.15
    save("cascade", fade_edges(echo(buf, 0.11, 0.45, 0.35)), 0.8)

    # Perfect clear: wide chord swell with sparkles.
    dur = 2.2
    t = t_axis(dur)
    chord = np.zeros_like(t)
    for n in [62, 69, 74, 77, 81, 86]:
        for det in (-0.12, 0.12):
            chord += np.sin(2 * np.pi * midi(n + det) * t) * 0.12
    chord *= env_ad(len(t), 0.25, 0.7)
    spark = np.zeros_like(t)
    for i in range(14):
        at(spark, bell(midi(int(rng.choice([86, 89, 93, 98, 101]))), 0.4, decay=0.12), 0.1 + i * 0.07, 0.35)
    save("perfect", fade_edges(echo(chord + spark, 0.13, 0.4, 0.3)), 0.9)

    # UI sounds.
    t = t_axis(0.06)
    save("ui_tap", fade_edges(np.sin(2 * np.pi * 1600 * t) * np.exp(-t * 90) * 0.6 + np.sin(2 * np.pi * 520 * t) * np.exp(-t * 60) * 0.5), 0.45)
    save("ui_back", fade_edges(np.sin(2 * np.pi * 1000 * t) * np.exp(-t * 90) * 0.6 + np.sin(2 * np.pi * 330 * t) * np.exp(-t * 60) * 0.5), 0.45)
    buf = np.zeros(int(0.12 * SR))
    at(buf, np.sin(2 * np.pi * 1300 * t) * np.exp(-t * 110), 0.0)
    at(buf, np.sin(2 * np.pi * 1950 * t) * np.exp(-t * 110), 0.045)
    save("ui_toggle", fade_edges(buf), 0.4)
    f = sweep(300, 900, 0.25)
    save("ui_whoosh", fade_edges(onepole_lp(noise(0.25), f) * env_ad(len(f), 0.08, 0.05)), 0.35)

    # Game over: descending minor phrase.
    buf = np.zeros(int(1.8 * SR))
    for i, n in enumerate([74, 70, 67, 62]):
        tt = t_axis(0.9)
        tone = (np.sin(2 * np.pi * midi(n) * tt) + 0.3 * np.sin(4 * np.pi * midi(n) * tt)) * np.exp(-tt * 3.5)
        at(buf, tone, i * 0.22, 0.5)
    save("game_over", fade_edges(echo(buf, 0.15, 0.4, 0.3)), 0.75)

    # New high score: bright ascending fanfare.
    buf = np.zeros(int(1.6 * SR))
    for i, n in enumerate([74, 78, 81, 86, 90]):
        at(buf, bell(midi(n), 0.7, decay=0.3), i * 0.08, 0.55)
    save("high_score", fade_edges(echo(buf, 0.12, 0.4, 0.3)), 0.85)

    # Countdown tick (last seconds of Time Attack).
    t = t_axis(0.08)
    save("tick", fade_edges(np.sin(2 * np.pi * 1200 * t) * np.exp(-t * 70)), 0.5)


# ---------------------------------------------------------------- MUSIC
BPM = 112
BEAT = 60.0 / BPM
BARS = 8
LOOP = BARS * 4 * BEAT
# D minor: Dm - Bb - F - C, two bars each.
CHORDS = [[50, 53, 57], [46, 50, 53], [53, 57, 60], [48, 52, 55]]


def loop_render(fn, tail=2.0):
    n = int(LOOP * SR)
    buf = np.zeros(n + int(tail * SR))
    fn(buf)
    out = buf[:n].copy()
    out[: len(buf) - n] += buf[n:]  # wrap the tail for a seamless loop
    return out


def music():
    def pad(buf):
        for ci, chord in enumerate(CHORDS):
            start = ci * 8 * BEAT
            dur = 8 * BEAT + 1.5
            t = t_axis(dur)
            tone = np.zeros_like(t)
            for n in chord + [chord[0] + 12]:
                for det in (-0.08, 0.0, 0.08):
                    f = midi(n + det)
                    tone += (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.12 * np.sin(6 * np.pi * f * t))
            lfo = 0.75 + 0.25 * np.sin(2 * np.pi * 0.18 * t + ci)
            e = np.minimum(1, t / 1.2) * np.minimum(1, np.maximum(0, (dur - t) / 1.5))
            at(buf, tone * lfo * e * 0.05, start)
        air = onepole_lp(noise(len(buf) / SR), 1200) * 0.02
        buf += air[: len(buf)]

    def perc(buf):
        steps = BARS * 16
        for s in range(steps):
            tpos = s * BEAT / 4
            if s % 8 == 0:
                tt = t_axis(0.35)
                kick = np.sin(2 * np.pi * np.cumsum(sweep(110, 42, 0.35)) / SR) * np.exp(-tt * 14)
                at(buf, kick, tpos, 0.9)
            if s % 8 == 4:
                tt = t_axis(0.18)
                rim = svf_bandpass(noise(0.18), 1800, 6) * np.exp(-tt * 35) + np.sin(2 * np.pi * 330 * tt) * np.exp(-tt * 40) * 0.3
                at(buf, rim, tpos, 0.45)
            if s % 4 == 2:
                tt = t_axis(0.05)
                at(buf, hp(noise(0.05), 6000) * np.exp(-tt * 90), tpos, 0.18)

    def bass(buf):
        for ci, chord in enumerate(CHORDS):
            root = chord[0] - 12
            for e8 in range(16):
                tpos = ci * 8 * BEAT + e8 * BEAT / 2
                note = root + (12 if e8 % 8 == 7 else 0)
                tt = t_axis(BEAT / 2)
                f = midi(note)
                tone = np.sin(2 * np.pi * f * tt) + 0.4 * np.sin(4 * np.pi * f * tt) + 0.15 * np.sin(6 * np.pi * f * tt)
                e = np.exp(-tt * 7) * np.minimum(1, tt / 0.004)
                at(buf, tone * e * (0.55 if e8 % 2 else 0.7), tpos)

    def arp(buf):
        pattern = [0, 1, 2, 3, 2, 1, 0, 2]
        for ci, chord in enumerate(CHORDS):
            notes = [chord[0] + 12, chord[1] + 12, chord[2] + 12, chord[0] + 24]
            for s in range(32):
                tpos = ci * 8 * BEAT + s * BEAT / 4
                n = notes[pattern[s % 8]]
                tt = t_axis(0.32)
                f = midi(n)
                tri = 2 / np.pi * np.arcsin(np.sin(2 * np.pi * f * tt))
                at(buf, tri * np.exp(-tt * 13) * 0.22, tpos)
        buf[:] = echo(buf, BEAT * 0.75, 0.35, 0.3, taps=4)

    def intensity(buf):
        steps = BARS * 16
        for s in range(steps):
            tpos = s * BEAT / 4
            tt = t_axis(0.06)
            at(buf, hp(noise(0.06), 7000) * np.exp(-tt * (70 if s % 2 else 45)), tpos, 0.16 if s % 2 else 0.24)
            if s % 16 == 12:
                tt = t_axis(0.25)
                at(buf, hp(noise(0.25), 3000) * np.exp(-tt * 14), tpos, 0.3)
        lead_line = [74, 77, 81, 79, 77, 74, 72, 74]
        for ci, chord in enumerate(CHORDS):
            for b in range(4):
                tpos = ci * 8 * BEAT + b * 2 * BEAT
                n = lead_line[(ci * 4 + b) % len(lead_line)]
                tt = t_axis(BEAT * 1.6)
                f = midi(n)
                saw = sum(np.sin(2 * np.pi * f * k * tt) / k for k in range(1, 7))
                vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * tt)
                at(buf, saw * vib * np.exp(-tt * 2.2) * np.minimum(1, tt / 0.02) * 0.09, tpos)
        buf[:] = echo(buf, BEAT * 0.5, 0.3, 0.25, taps=3)

    layers = [("music_l1_ambient", pad, 0.6), ("music_l2_perc", perc, 0.7), ("music_l3_bass", bass, 0.6),
              ("music_l4_arp", arp, 0.55), ("music_l5_intensity", intensity, 0.55)]
    for name, fn, peak in layers:
        save(name, loop_render(fn), peak)


if __name__ == "__main__":
    sfx()
    music()
    print("Audio written to", os.path.abspath(OUT))
