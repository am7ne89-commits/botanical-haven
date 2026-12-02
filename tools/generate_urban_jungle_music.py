"""Urban-jungle lo-fi music for Botanical Haven (numpy synthesis, original).

    python tools/generate_urban_jungle_music.py

Mono 22.05 kHz 16-bit WAV in assets/audio/, seamless loops:
  music_urban_jungle_day.wav    84 bpm lo-fi: a dusty boom-bap groove
                                (soft kick, rim-snare, swung shakers), warm
                                electric-piano 9th chords (Fmaj9 / Em7 /
                                Dm9 / Cmaj9), a round sub bass, a kalimba
                                melody, tropical birds and rain-forest
                                insects far away, vinyl crackle, all through
                                a gentle low-pass (a greenhouse in the city).
  music_urban_jungle_night.wav  72 bpm, the moonlit version: brushes instead
                                of a snare, sparser chords lower down,
                                marimba, crickets and a far-off owl.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(84)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def t_of(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def lowpass(x, cutoff):
    a = 1 - np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a * (x[i] - acc)
        y[i] = acc
    return y


def write(name, x, peak=0.62):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) or 1.0) * peak
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print("wrote", name, "%.1fs" % (len(x) / RATE))


def place(track, start, sound):
    i = int(start * RATE) % len(track)
    end = min(len(track), i + len(sound))
    track[i:end] += sound[: end - i]
    rest = len(sound) - (end - i)
    if rest > 0:
        track[:rest] += sound[end - i:]


# ------------------------------------------------------------ instruments --

def kick(vel=1.0):
    t = t_of(0.35)
    f = 48 + 70 * np.exp(-t / 0.03)
    body = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / 0.18)
    click = rng.normal(0, 1, len(t)) * np.exp(-t / 0.003) * 0.15
    return (body + click) * vel


def rim(vel=1.0):
    t = t_of(0.18)
    tone = np.sin(2 * np.pi * 820 * t) * np.exp(-t / 0.02) * 0.5
    noise = lowpass(rng.normal(0, 1, len(t)), 3500) * np.exp(-t / 0.05)
    return (tone + noise * 0.8) * vel


def brush(vel=1.0):
    t = t_of(0.25)
    noise = rng.normal(0, 1, len(t))
    return (noise - lowpass(noise, 1500)) * np.minimum(1, t / 0.02) * np.exp(-t / 0.09) * vel * 0.5


def shaker(vel=1.0):
    t = t_of(0.09)
    noise = rng.normal(0, 1, len(t))
    return (noise - lowpass(noise, 4000)) * np.minimum(1, t / 0.01) * np.exp(-t / 0.03) * vel * 0.35


def epiano(freq, dur, vel):
    """Warm electric piano (Rhodes-like): bell partial over a soft tine."""
    t = t_of(dur)
    tremolo = 1 + 0.12 * np.sin(2 * np.pi * 4.5 * t)
    out = np.sin(2 * np.pi * freq * t) * np.exp(-t / 1.4)
    out += 0.35 * np.sin(2 * np.pi * freq * 2 * t) * np.exp(-t / 0.5)
    out += 0.12 * np.sin(2 * np.pi * freq * 3.98 * t) * np.exp(-t / 0.12)
    env = np.minimum(1, t / 0.008) * np.clip((dur - t) / 0.12, 0, 1)
    return out * env * tremolo * vel


def bass(freq, dur, vel):
    t = t_of(dur)
    out = np.sin(2 * np.pi * freq * t) + 0.25 * np.sin(2 * np.pi * freq * 2 * t)
    return out * np.minimum(1, t / 0.01) * np.exp(-t / 0.9) * np.clip((dur - t) / 0.08, 0, 1) * vel


def kalimba(freq, vel):
    t = t_of(1.2)
    out = np.sin(2 * np.pi * freq * t) * np.exp(-t / 0.45)
    out += 0.4 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-t / 0.05)
    return out * np.minimum(1, t / 0.002) * vel


def marimba(freq, vel):
    t = t_of(0.9)
    out = np.sin(2 * np.pi * freq * t) * np.exp(-t / 0.3) + 0.3 * np.sin(2 * np.pi * freq * 4 * t) * np.exp(-t / 0.04)
    return out * np.minimum(1, t / 0.003) * vel


def bird(kind="tropical"):
    """A short bird call: a chirp sweep (tropical) or a two-note whistle."""
    if kind == "tropical":
        t = t_of(0.35)
        f = 2400 + 1400 * np.sin(np.pi * t / 0.35) + 300 * np.sin(2 * np.pi * 28 * t)
        return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.sin(np.pi * t / 0.35) ** 2 * 0.25
    t = t_of(0.6)
    f = np.where(t < 0.25, 1800, 1500)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * (np.sin(np.pi * np.minimum(t, 0.25) / 0.25) ** 2 * (t < 0.25)
                                                       + np.sin(np.pi * np.clip(t - 0.3, 0, 0.3) / 0.3) ** 2 * (t >= 0.3)) * 0.2


def owl():
    t = t_of(0.9)
    f = 420 - 40 * t
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.sin(np.pi * t / 0.9) ** 3 * 0.18


def insects(length, rate_hz, pitch):
    t = np.arange(length) / RATE
    buzz = np.sin(2 * np.pi * pitch * t) * (0.5 + 0.5 * np.sin(2 * np.pi * rate_hz * t)) ** 6
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * 0.07 * t)
    return buzz * swell * 0.03


def crackle(length):
    x = np.zeros(length)
    pops = rng.integers(0, length, int(length / RATE * 9))
    x[pops] = rng.normal(0, 1, len(pops)) * 0.5
    hiss = rng.normal(0, 1, length) * 0.006
    return lowpass(x, 5000) + lowpass(hiss, 3000)


# ------------------------------------------------------------------ songs --

CHORDS = [[53, 57, 60, 64, 67], [52, 55, 59, 62, 66], [50, 53, 57, 60, 64], [48, 52, 55, 59, 62]]  # Fmaj9 Em7 Dm9 Cmaj9
SCALE = [72, 74, 76, 79, 81, 84]  # C major pentatonic, bright on top


def song(bpm, bars, night):
    beat = 60.0 / bpm
    length = int(bars * 4 * beat * RATE)
    track = np.zeros(length)
    swing = beat * 0.08
    for bar in range(bars):
        t0 = bar * 4 * beat
        chord = CHORDS[bar % len(CHORDS)]
        low = 12 if night else 0
        # Drums: boom-bap (kick 1 and the "and" of 3, snare 2 and 4).
        for step in range(8):
            at = t0 + step * beat / 2 + (swing if step % 2 else 0.0)
            if step in (0, 5) or (step == 3 and bar % 2 == 1 and not night):
                place(track, at, kick(0.9 if step == 0 else 0.7))
            if step in (2, 6):
                place(track, at, brush(0.8) if night else rim(0.55))
            if not night or step % 2 == 0:
                place(track, at, shaker(0.5 + 0.3 * rng.random()))
        # Chords: electric piano, a little strum, held for the bar.
        for j, n in enumerate(chord[1:]):
            if night and j == 3:
                continue
            place(track, t0 + j * 0.018 + rng.normal(0, 0.004), epiano(midi(n - low), 4 * beat * 0.95, 0.2 + rng.random() * 0.05))
        if bar % 2 == 1 and not night:
            for j, n in enumerate(chord[2:4]):
                place(track, t0 + 2.5 * beat + j * 0.02, epiano(midi(n + 12), beat * 1.2, 0.1))
        # Sub bass: root, then a walk up on beat 3.
        place(track, t0, bass(midi(chord[0] - 12), beat * 2.4, 0.55))
        place(track, t0 + 2.5 * beat, bass(midi(chord[0] - 12 + (7 if bar % 2 else 5)), beat * 1.3, 0.4))
        # Melody: kalimba by day, marimba by night, a few notes per bar.
        for k in range(3 if night else 5):
            if rng.random() < 0.3:
                continue
            n = SCALE[rng.integers(0, len(SCALE))] - (12 if night else 0)
            at = t0 + (k * (0.75 if night else 0.75) + rng.choice([0.0, 0.5])) * beat
            place(track, at, (marimba if night else kalimba)(midi(n), 0.22 + rng.random() * 0.08))
    # The jungle around: birds by day, crickets and an owl at night.
    seconds = length / RATE
    for k in range(int(seconds / (6 if not night else 9))):
        at = rng.random() * seconds
        place(track, at, owl() if night and k % 3 == 0 else bird("tropical" if (k % 2 or night) else "whistle"))
    track += insects(length, 18.0 if night else 9.0, 4200 if night else 3100)
    track = lowpass(track, 4200 if not night else 3200)
    track += crackle(length)
    return track


if __name__ == "__main__":
    write("music_urban_jungle_day.wav", song(84, 16, False), 0.6)
    write("music_urban_jungle_night.wav", song(72, 12, True), 0.5)
