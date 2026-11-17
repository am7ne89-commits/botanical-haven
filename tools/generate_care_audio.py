"""Generates the plant-care tool sounds and the nature ambience loops.

Synthesized from scratch like tools/generate_audio.py. Run from the project root:

    python tools/generate_care_audio.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
random.seed(11)


def write_wav(name, samples, peak=0.7):
    top = max(1e-9, max(abs(s) for s in samples))
    scale = peak / top
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in samples))
    print(f"wrote {name} ({len(samples) / RATE:.1f}s)")


def lowpass(samples, cutoff):
    a = 1 - math.exp(-2 * math.pi * cutoff / RATE)
    out, y = [], 0.0
    for s in samples:
        y += a * (s - y)
        out.append(y)
    return out


def highpass(samples, cutoff):
    low = lowpass(samples, cutoff)
    return [s - l for s, l in zip(samples, low)]


def snip():
    """Two crisp blade clicks of the pruning shears."""
    out = [0.0] * int(0.3 * RATE)
    for start in (0.0, 0.11):
        for i in range(int(0.05 * RATE)):
            t = i / RATE
            env = math.exp(-t * 90)
            out[int(start * RATE) + i] += env * (random.uniform(-1, 1) + 0.6 * math.sin(2 * math.pi * 3100 * t))
    return highpass(out, 1500)


def mist():
    """A soft pump-spray hiss."""
    dur = 0.55
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        env = min(1.0, t / 0.02) * math.exp(-t * 5.5)
        out.append(env * random.uniform(-1, 1))
    return lowpass(highpass(out, 2500), 7000)


def chirp(f0, f1, dur):
    out, phase = [], 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        f = f0 + (f1 - f0) * (t / dur)
        phase += 2 * math.pi * f / RATE
        env = math.sin(math.pi * t / dur) ** 2
        out.append(env * math.sin(phase))
    return out


def birds(seconds=12.0):
    """Sparse, distant birdsong over a light breeze; loops cleanly."""
    n = int(seconds * RATE)
    buf = lowpass([random.uniform(-1, 1) * 0.04 for _ in range(n)], 400)
    t = 0.3
    while t < seconds - 1.0:
        base = random.uniform(2600, 4200)
        for k in range(random.randint(2, 5)):
            f0 = base * random.uniform(0.9, 1.1)
            voice = chirp(f0, f0 * random.uniform(1.15, 1.4), random.uniform(0.05, 0.11))
            start = int((t + k * random.uniform(0.09, 0.14)) * RATE)
            for i, v in enumerate(voice):
                if start + i < n:
                    buf[start + i] += 0.35 * v
        t += random.uniform(0.9, 2.2)
    return buf


def crickets(seconds=12.0):
    """A soft cricket chorus: pulsed high tones in a few voices."""
    n = int(seconds * RATE)
    buf = [0.0] * n
    for voice in range(3):
        f = random.uniform(4200, 5200)
        rate = random.uniform(1.4, 2.0)
        offset = random.uniform(0, 1)
        for i in range(n):
            t = i / RATE
            cycle = (t * rate + offset) % 1.0
            # Three quick pulses at the start of each chirp.
            pulse = 0.0
            if cycle < 0.18:
                pulse = max(0.0, math.sin(math.pi * (cycle / 0.06 % 1.0)))
            buf[i] += 0.25 * pulse * math.sin(2 * math.pi * f * t)
    return buf


def wipe():
    """Two soft cloth swishes."""
    out = []
    for i in range(int(0.6 * RATE)):
        t = i / RATE
        env = math.sin(math.pi * min(1.0, (t % 0.3) / 0.3)) ** 2
        out.append(env * random.uniform(-1, 1))
    return lowpass(highpass(out, 600), 3000)


def wind(seconds=12.0):
    """Soft wind: filtered noise that swells and fades; loops cleanly."""
    n = int(seconds * RATE)
    noise = [random.uniform(-1, 1) for _ in range(n)]
    low = lowpass(noise, 500)
    out = []
    for i in range(n):
        t = i / RATE
        swell = 0.55 + 0.45 * math.sin(2 * math.pi * t / seconds) * math.sin(2 * math.pi * 3 * t / seconds)
        out.append(low[i] * swell)
    return out


write_wav("snip.wav", snip(), peak=0.45)
write_wav("wipe.wav", wipe(), peak=0.3)
write_wav("mist.wav", mist(), peak=0.35)
write_wav("birds_loop.wav", birds(), peak=0.4)
write_wav("crickets_loop.wav", crickets(), peak=0.3)
write_wav("wind_loop.wav", wind(), peak=0.35)
