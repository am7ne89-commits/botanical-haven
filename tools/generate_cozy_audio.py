"""Cozy acoustic music and tactile foley for Botanical Haven (numpy synthesis).

    python tools/generate_cozy_audio.py

Everything is synthesized from scratch (original, free to use), mono
22.05 kHz 16-bit WAV in assets/audio/:
  music_felt_day.wav     felt piano + music box in F Lydian (Fmaj7#11 / G/F /
                         Am7 / Cmaj7), 72 bpm, soft velocity variation,
                         seamless loop (the tail wraps onto the start).
  music_felt_night.wav   the starlight version: slower (60 bpm), lower,
                         sparser, more music box.
  foley_tap.wav          UI hover: a soft wooden desk tap.
  foley_rustle.wav       UI click: a crisp parchment page rustle.
  foley_water.wav        watering: bubbly droplet plinks over a soft mist hiss.
  snip.wav               pruning shears: a crisp double metallic snip + leaves.
  coin.wav / register_ding.wav   antique brass coin chime (+ a wooden drawer
                         slide for the register).
  foley_harp.wav         spells and hybridization: a harp arpeggio in F Lydian.
  foley_truck.wav        the delivery truck: a soft distant engine rumble.
  foley_crate.wav        a wooden crate set down on the dock.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(29)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def write(name, x, peak=0.7):
    x = np.asarray(x, dtype=np.float64)
    top = np.max(np.abs(x)) or 1.0
    data = (np.clip(x / top * peak, -1, 1) * 32767).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print("wrote", name, "%.1fs" % (len(x) / RATE))


def onepole_lp(x, cutoff):
    a = 1 - np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, s in enumerate(x):
        acc += a * (s - acc)
        y[i] = acc
    return y


def hp(x, cutoff):
    return x - onepole_lp(x, cutoff)


def t_of(seconds):
    return np.arange(int(seconds * RATE)) / RATE


# ------------------------------------------------------------- instruments --

def felt_piano(freq, dur, vel):
    """Felt piano: soft hammer (gentle 12 ms attack), warm partials that
    fade faster the higher they are, a little detune."""
    t = t_of(dur)
    out = np.zeros_like(t)
    for k, amp in enumerate((1.0, 0.42, 0.18, 0.08, 0.04), start=1):
        detune = 1 + (rng.random() - 0.5) * 0.002
        decay = 1.6 / (1 + 0.6 * (k - 1))
        out += amp * np.sin(2 * np.pi * freq * k * detune * t) * np.exp(-t / decay)
    attack = np.minimum(1, t / 0.012)
    release = np.minimum(1, (dur - t) / 0.08)
    return out * attack * np.clip(release, 0, 1) * vel


def music_box(freq, dur, vel):
    """Music-box tine: bright inharmonic partials, quick decay."""
    t = t_of(dur)
    out = np.sin(2 * np.pi * freq * t) * np.exp(-t / 0.9)
    out += 0.3 * np.sin(2 * np.pi * freq * 2.76 * t) * np.exp(-t / 0.35)
    out += 0.12 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-t / 0.15)
    return out * np.minimum(1, t / 0.003) * vel


def pluck(freq, dur, vel):
    """Karplus-Strong harp string."""
    n = int(dur * RATE)
    period = max(2, int(RATE / freq))
    buf = rng.uniform(-1, 1, period)
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % period]
        buf[i % period] = 0.5 * (buf[i % period] + buf[(i + 1) % period]) * 0.996
    return onepole_lp(out, 3500) * vel


def place(track, start, sound):
    i = int(start * RATE) % len(track)
    end = min(len(track), i + len(sound))
    track[i:end] += sound[: end - i]
    # Wrap the tail onto the start for a seamless loop.
    rest = len(sound) - (end - i)
    if rest > 0:
        track[:rest] += sound[end - i:]


# ------------------------------------------------------------------- music --

# F Lydian voicings (MIDI): Fmaj7#11, G/F, Am7, Cmaj7.
CHORDS = [[53, 57, 60, 64, 71], [53, 55, 59, 62, 67], [57, 60, 64, 67, 72], [48, 55, 59, 64, 67]]
SCALE = [65, 67, 69, 71, 72, 74, 76, 77, 79, 81]


def compose(bpm, bars, low, sparse, box_share):
    beat = 60.0 / bpm
    length = bars * 4 * beat
    track = np.zeros(int(length * RATE))
    for bar in range(bars):
        chord = CHORDS[bar % len(CHORDS)]
        t0 = bar * 4 * beat
        # The bass note and a soft open chord on beat one.
        place(track, t0, felt_piano(midi(chord[0] - 12 - low), 4 * beat, 0.55))
        for j, n in enumerate(chord[1:4]):
            place(track, t0 + 0.02 * j + rng.normal(0, 0.006), felt_piano(midi(n - low), 3.5 * beat, 0.32 + rng.random() * 0.08))
        # A gentle arpeggio in eighths, notes left out now and then.
        for step in range(8):
            if rng.random() < sparse:
                continue
            n = chord[(step * 3) % len(chord)] + 12 - low
            when = t0 + step * beat / 2 + rng.normal(0, 0.012)
            vel = 0.22 + rng.random() * 0.14
            sound = music_box(midi(n), 1.6, vel * 0.8) if rng.random() < box_share else felt_piano(midi(n), 1.8, vel)
            place(track, when, sound)
        # A little melody every other bar, on the Lydian scale.
        if bar % 2 == 1:
            for step in range(3):
                n = SCALE[rng.integers(0, len(SCALE))] + 12 - low
                place(track, t0 + (1 + step * 1.25) * beat + rng.normal(0, 0.01), music_box(midi(n), 1.8, 0.28 + rng.random() * 0.1))
    # Warm: roll off the top; a tiny room tone of soft noise.
    track = onepole_lp(track, 3800)
    track += onepole_lp(rng.normal(0, 0.004, len(track)), 900)
    return track


# ------------------------------------------------------------------ foley --

def wood_tap():
    t = t_of(0.14)
    knock = onepole_lp(rng.normal(0, 1, len(t)), 1400) * np.exp(-t / 0.012)
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.05) * 0.8
    return knock + body


def page_rustle():
    t = t_of(0.22)
    noise = hp(rng.normal(0, 1, len(t)), 1800)
    flutter = 0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 28 * t + rng.random()))
    env = np.minimum(1, t / 0.01) * np.exp(-t / 0.07)
    low = np.sin(2 * np.pi * 140 * t) * np.exp(-t / 0.03) * 0.25
    return noise * flutter * env + low


def water():
    out = np.zeros(int(0.9 * RATE))
    t = t_of(0.9)
    hiss = hp(rng.normal(0, 1, len(t)), 3000) * np.exp(-t / 0.35) * 0.18
    out += hiss
    for k in range(6):
        start = 0.03 + k * 0.11 + rng.random() * 0.05
        f0 = 900 + rng.random() * 700
        tt = t_of(0.12)
        f = f0 * (1 + 1.6 * tt / 0.12)  # the bubble's rising pitch
        drop = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-tt / 0.035) * (0.6 + rng.random() * 0.4)
        i = int(start * RATE)
        out[i:i + len(drop)] += drop[: len(out) - i]
    return out


def snip():
    out = np.zeros(int(0.45 * RATE))
    for start in (0.0, 0.09):
        tt = t_of(0.08)
        ring = (np.sin(2 * np.pi * 3600 * tt) + 0.6 * np.sin(2 * np.pi * 5200 * tt)) * np.exp(-tt / 0.012)
        click = hp(rng.normal(0, 1, len(tt)), 2500) * np.exp(-tt / 0.004)
        i = int(start * RATE)
        out[i:i + len(tt)] += ring * 0.6 + click
    tt = t_of(0.3)
    leaves = hp(rng.normal(0, 1, len(tt)), 1500) * np.minimum(1, tt / 0.02) * np.exp(-tt / 0.1) * 0.25
    i = int(0.12 * RATE)
    out[i:i + len(tt)] += leaves
    return out


def brass_chime(n=3):
    out = np.zeros(int(0.9 * RATE))
    for k in range(n):
        tt = t_of(0.7)
        f = 2100 + rng.random() * 400
        tone = (np.sin(2 * np.pi * f * tt) + 0.5 * np.sin(2 * np.pi * f * 2.4 * tt) + 0.25 * np.sin(2 * np.pi * f * 3.9 * tt)) * np.exp(-tt / 0.18)
        i = int((0.02 + k * 0.07) * RATE)
        out[i:i + len(tt)] += tone[: len(out) - i] * (0.7 + 0.3 * rng.random())
    return out


def drawer():
    t = t_of(0.4)
    env = np.sin(np.pi * np.minimum(1, t / 0.38)) ** 1.5
    slide = onepole_lp(rng.normal(0, 1, len(t)), 500) * env
    thunk = np.sin(2 * np.pi * 120 * t) * np.exp(-np.maximum(0, t - 0.36) / 0.03) * (t > 0.36) * 0.8
    return slide + thunk


def harp():
    out = np.zeros(int(1.8 * RATE))
    for k, n in enumerate([65, 69, 72, 76, 79, 83]):  # F A C E G B: F Lydian colour
        s = pluck(midi(n), 1.5, 0.8 - k * 0.06)
        i = int(k * 0.07 * RATE)
        out[i:i + len(s)] += s[: len(out) - i]
    return out


def truck():
    t = t_of(2.4)
    f = 48 + 6 * np.sin(2 * np.pi * 0.7 * t)
    phase = np.cumsum(f) / RATE
    engine = np.sign(np.sin(2 * np.pi * phase)) * 0.6 + np.sin(2 * np.pi * 2 * phase) * 0.4
    engine = onepole_lp(engine, 260) * (0.75 + 0.25 * np.sin(2 * np.pi * 9 * t))
    env = np.minimum(1, t / 0.6) * np.minimum(1, (2.4 - t) / 0.8)
    return engine * env


def crate():
    t = t_of(0.35)
    thump = np.sin(2 * np.pi * 70 * t) * np.exp(-t / 0.08)
    wood = onepole_lp(rng.normal(0, 1, len(t)), 1200) * np.exp(-t / 0.02) * 0.7
    rattle = hp(rng.normal(0, 1, len(t)), 2000) * np.exp(-np.maximum(0, t - 0.05) / 0.03) * (t > 0.05) * 0.15
    return thump + wood + rattle


if __name__ == "__main__":
    write("music_felt_day.wav", compose(72, 16, 0, 0.25, 0.3), 0.6)
    write("music_felt_night.wav", compose(60, 12, 5, 0.5, 0.6), 0.5)
    write("foley_tap.wav", wood_tap(), 0.5)
    write("foley_rustle.wav", page_rustle(), 0.45)
    write("foley_water.wav", water(), 0.6)
    write("snip.wav", snip(), 0.6)
    write("coin.wav", brass_chime(2), 0.55)
    write("register_ding.wav", np.concatenate([drawer(), brass_chime(3)]), 0.6)
    write("foley_harp.wav", harp(), 0.6)
    write("foley_truck.wav", truck(), 0.5)
    write("foley_crate.wav", crate(), 0.6)
