"""Generates Botanical Haven's wizarding soundscape as WAV files.

Original music and sound effects, synthesized from scratch (bell partials,
Karplus-Strong plucked strings, filtered noise), so they are free to use:
    music_celesta_loop.wav  twinkling celesta / music-box arpeggios over harp
                            plucks and a warm pad (inside the shop)
    fireplace_loop.wav      cozy crackling fire (closed rooms)
    forest_chimes_loop.wav  airy wind and wind chimes (Enchanted Forest)
    market_lute_loop.wav    a lute melody, chimes and a far-off crowd (Market)
    door_chime.wav          enchanted brass bell tinkle (a creature arrives)
    magic_sparkle.wav       shimmering crystal glissando (diagnosis, magic)
    vial_clink.wav          two glass vials clinking
    success_chord.wav       a bright magical chord (a potion succeeds)
    coin_heavy.wav          heavy gold coins clinking
    door_creak.wav          a heavy oak door creaking open
    owl_hoot.wav            a soft owl hoot (a letter arrives)
Run from the project root:
    python tools/generate_wizard_audio.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
random.seed(11)


def note(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def write_wav(name, samples, peak=0.7):
    top = max(1e-9, max(abs(s) for s in samples))
    scale = peak / top
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * scale)) * 32767)) for s in samples))
    print("wrote", name, round(len(samples) / RATE, 1), "s")


def add(buf, start, samples, gain=1.0, wrap=False):
    n = len(buf)
    for i, s in enumerate(samples):
        j = start + i
        if j >= n:
            if not wrap:
                break
            j %= n
        buf[j] += s * gain


def bell(freq, dur, decay=1.6, partials=((1, 1.0), (2.0, 0.45), (3.01, 0.22), (4.2, 0.12), (5.4, 0.06))):
    """Celesta / music-box / bell: inharmonic partials, fast attack, decay."""
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        env = min(1.0, t / 0.004) * math.exp(-t * decay)
        s = 0.0
        for ratio, amp in partials:
            s += amp * math.sin(2 * math.pi * freq * ratio * t) * math.exp(-t * decay * ratio * 0.6)
        out.append(s * env)
    return out


def pluck(freq, dur, brightness=0.5, damping=0.996):
    """Karplus-Strong plucked string (harp, lute)."""
    period = max(2, int(RATE / freq))
    ring = [random.uniform(-1, 1) for _ in range(period)]
    # Darker attack for a warmer string.
    for _ in range(int((1 - brightness) * 3)):
        ring = [(ring[i] + ring[i - 1]) * 0.5 for i in range(period)]
    out = []
    idx = 0
    for i in range(int(dur * RATE)):
        a = ring[idx]
        b = ring[(idx + 1) % period]
        ring[idx] = (a + b) * 0.5 * damping
        out.append(a)
        idx = (idx + 1) % period
    return out


def pad(freqs, dur, gain=0.18):
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        env = min(1.0, t / 1.2) * min(1.0, (dur - t) / 1.2)
        s = sum(math.sin(2 * math.pi * f * t + k) * (0.6 if k % 2 else 1.0) for k, f in enumerate(freqs))
        out.append(s * env * gain / len(freqs))
    return out


def lowpass(samples, k):
    out = []
    y = 0.0
    for s in samples:
        y += k * (s - y)
        out.append(y)
    return out


# ------------------------------------------------------------------ music --

def celesta_loop():
    bpm = 84
    beat = 60 / bpm
    # D major: D - Bm - G - A, then Em - G - D/F# - A (original progression).
    chords = [[62, 66, 69], [59, 62, 66], [55, 59, 62], [57, 61, 64],
              [52, 55, 59], [55, 59, 62], [54, 57, 62], [57, 61, 64]]
    bars = len(chords)
    total = int(bars * 4 * beat * RATE)
    buf = [0.0] * total
    patterns = [[0, 1, 2, 1, 2, 3, 2, 1], [0, 2, 1, 3, 2, 1, 2, 3]]
    for bar, chord in enumerate(chords):
        start = int(bar * 4 * beat * RATE)
        # Harp: root and fifth plucked on beats 1 and 3.
        for b, n in ((0, chord[0] - 12), (2, chord[0] - 5)):
            add(buf, start + int(b * beat * RATE), pluck(note(n), 2.6, 0.4, 0.997), 0.55, wrap=True)
        # Warm pad under the bar.
        add(buf, start, pad([note(n - 12) for n in chord], 4 * beat + 0.4), 1.0, wrap=True)
        # Celesta arpeggio in eighth notes, two octaves up, music-box sparkle.
        tones = chord + [chord[0] + 12]
        for k, p in enumerate(patterns[bar % 2]):
            n = tones[p] + 12
            add(buf, start + int(k * beat * 0.5 * RATE), bell(note(n), 1.8, 2.4), 0.32, wrap=True)
        # A little melody note on the last beat, every other bar.
        if bar % 2 == 1:
            add(buf, start + int(3 * beat * RATE), bell(note(chord[2] + 24), 2.0, 1.8), 0.2, wrap=True)
    return lowpass(buf, 0.55)


def fireplace_loop():
    total = int(10 * RATE)
    buf = [0.0] * total
    y = 0.0
    for i in range(total):
        y += 0.02 * (random.uniform(-1, 1) - y)
        buf[i] = y * 0.6
    for _ in range(140):
        at = random.randrange(total)
        length = random.randint(80, 500)
        amp = random.uniform(0.2, 0.9)
        for k in range(length):
            buf[(at + k) % total] += random.uniform(-1, 1) * amp * math.exp(-k / (length * 0.25))
    return lowpass(buf, 0.35)


def forest_loop():
    total = int(24 * RATE)
    buf = [0.0] * total
    y = 0.0
    for i in range(total):
        t = i / RATE
        y += 0.01 * (random.uniform(-1, 1) - y)
        gust = 0.5 + 0.5 * math.sin(2 * math.pi * t / 8.0) * math.sin(2 * math.pi * t / 24.0)
        buf[i] = y * (0.5 + gust)
    penta = [74, 76, 79, 81, 83, 86, 88, 91]
    for _ in range(46):
        at = random.randrange(total)
        add(buf, at, bell(note(random.choice(penta)), 3.0, 1.1), random.uniform(0.08, 0.18), wrap=True)
    return buf


def market_loop():
    bpm = 104
    beat = 60 / bpm
    total = int(16 * beat * 4 * RATE / 2)
    buf = [0.0] * total
    # D dorian lute line (original), eighth and quarter notes.
    melody = [62, 65, 69, 67, 65, 64, 62, 60, 62, 69, 72, 71, 69, 67, 65, 64,
              62, 65, 67, 69, 72, 69, 67, 65, 64, 65, 67, 64, 62, 60, 62, 62]
    for k, n in enumerate(melody):
        add(buf, int(k * beat * 0.5 * RATE), pluck(note(n), 1.2, 0.7, 0.993), 0.5, wrap=True)
    for k in range(0, len(melody), 4):
        add(buf, int(k * beat * 0.5 * RATE), pluck(note(50 if (k // 8) % 2 == 0 else 48), 1.8, 0.4, 0.995), 0.45, wrap=True)
    for _ in range(10):
        add(buf, random.randrange(total), bell(note(random.choice([86, 88, 93])), 2.0, 2.0), 0.08, wrap=True)
    # Far-off crowd murmur: band of soft noise.
    y = 0.0
    z = 0.0
    for i in range(total):
        y += 0.08 * (random.uniform(-1, 1) - y)
        z += 0.02 * (y - z)
        buf[i] += (y - z) * 0.35
    return buf


# -------------------------------------------------------------------- sfx --

def door_chime():
    buf = [0.0] * int(1.6 * RATE)
    for k, n in enumerate([93, 89, 86, 89]):
        add(buf, int(k * 0.07 * RATE), bell(note(n), 1.4, 3.0, ((1, 1.0), (2.76, 0.5), (5.4, 0.25), (8.9, 0.1))), 0.6)
    return buf


def magic_sparkle():
    buf = [0.0] * int(1.4 * RATE)
    for k in range(9):
        n = 84 + [0, 2, 4, 7, 9, 12, 14, 16, 19][k]
        add(buf, int(k * 0.045 * RATE), bell(note(n), 1.0, 4.0, ((1, 1.0), (3.0, 0.2), (6.2, 0.1))), 0.35)
    shimmer = []
    for i in range(int(1.2 * RATE)):
        t = i / RATE
        shimmer.append(random.uniform(-1, 1) * math.exp(-t * 3.0) * 0.06)
    add(buf, 0, lowpass(shimmer, 0.9))
    return buf


def vial_clink():
    buf = [0.0] * int(0.7 * RATE)
    glass = ((1, 1.0), (2.32, 0.6), (4.25, 0.35), (6.8, 0.2))
    add(buf, 0, bell(2350, 0.6, 9.0, glass), 0.7)
    add(buf, int(0.12 * RATE), bell(2780, 0.5, 10.0, glass), 0.5)
    return buf


def success_chord():
    buf = [0.0] * int(2.6 * RATE)
    for k, n in enumerate([74, 78, 81, 86, 90]):
        add(buf, int(k * 0.06 * RATE), bell(note(n), 2.4, 1.4), 0.4)
        add(buf, int(k * 0.06 * RATE), pluck(note(n - 12), 2.2, 0.5, 0.997), 0.35)
    add(buf, 0, pad([note(62), note(66), note(69)], 2.5, 0.5))
    return buf


def coin_heavy():
    buf = [0.0] * int(1.1 * RATE)
    metal = ((1, 1.0), (2.4, 0.6), (3.9, 0.45), (5.7, 0.3))
    for k in range(6):
        add(buf, int((k * 0.075 + random.uniform(0, 0.02)) * RATE), bell(random.uniform(1700, 2600), 0.5, 8.0, metal), random.uniform(0.4, 0.7))
    thud = [math.sin(2 * math.pi * 180 * i / RATE) * math.exp(-i / (RATE * 0.05)) for i in range(int(0.2 * RATE))]
    add(buf, 0, thud, 0.4)
    return buf


def door_creak():
    out = []
    phase = 0.0
    dur = 1.6
    for i in range(int(dur * RATE)):
        t = i / RATE
        f = 95 + 40 * math.sin(t * 3.1) + 25 * math.sin(t * 11.0) + random.uniform(-6, 6)
        phase += f / RATE
        saw = (phase % 1.0) * 2 - 1
        stick = 0.6 + 0.4 * math.sin(t * 37.0) ** 2
        env = min(1.0, t / 0.08) * min(1.0, (dur - t) / 0.4)
        out.append(saw * stick * env)
    out = lowpass(out, 0.25)
    thud = [math.sin(2 * math.pi * 70 * i / RATE) * math.exp(-i / (RATE * 0.08)) for i in range(int(0.3 * RATE))]
    buf = out + [0.0] * int(0.4 * RATE)
    add(buf, int(1.45 * RATE), thud, 1.5)
    return buf


def owl_hoot():
    buf = [0.0] * int(1.6 * RATE)
    for start, f0, dur in ((0.0, 420, 0.32), (0.45, 400, 0.22), (0.75, 380, 0.6)):
        part = []
        for i in range(int(dur * RATE)):
            t = i / RATE
            f = f0 * (1.0 - 0.08 * t / dur)
            env = math.sin(math.pi * min(1.0, t / dur)) ** 1.5
            breath = random.uniform(-1, 1) * 0.08
            part.append((math.sin(2 * math.pi * f * t) + 0.3 * math.sin(4 * math.pi * f * t) + breath) * env)
        add(buf, int(start * RATE), lowpass(part, 0.4))
    return buf


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    write_wav("music_celesta_loop.wav", celesta_loop(), 0.6)
    write_wav("fireplace_loop.wav", fireplace_loop(), 0.5)
    write_wav("forest_chimes_loop.wav", forest_loop(), 0.55)
    write_wav("market_lute_loop.wav", market_loop(), 0.6)
    write_wav("door_chime.wav", door_chime())
    write_wav("magic_sparkle.wav", magic_sparkle())
    write_wav("vial_clink.wav", vial_clink())
    write_wav("success_chord.wav", success_chord())
    write_wav("coin_heavy.wav", coin_heavy())
    write_wav("door_creak.wav", door_creak())
    write_wav("owl_hoot.wav", owl_hoot())
