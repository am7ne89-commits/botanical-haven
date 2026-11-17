"""Generates Botanical Haven's music loop and sound effects as WAV files.

Everything is synthesized from scratch (sine waves, noise, envelopes), so the
audio is original and free to use. Run from the project root:

    python tools/generate_audio.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
random.seed(7)


def note(n):
    """MIDI note number to frequency."""
    return 440.0 * 2 ** ((n - 69) / 12)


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


def add(buf, start, voice, loop=False):
    n = len(buf)
    for i, v in enumerate(voice):
        j = start + i
        if loop:
            buf[j % n] += v
        elif j < n:
            buf[j] += v


def keys(freq, dur, vol):
    """Soft electric-piano tone: sine plus a little bell harmonic, slow decay."""
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        env = min(1.0, t / 0.012) * math.exp(-t * 1.6)
        trem = 1 + 0.08 * math.sin(2 * math.pi * 4.5 * t)
        tone = math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(2 * math.pi * freq * 2 * t) * math.exp(-t * 4) \
            + 0.08 * math.sin(2 * math.pi * freq * 3.01 * t) * math.exp(-t * 7)
        out.append(vol * env * trem * tone)
    return out


def bass(freq, dur, vol):
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        env = min(1.0, t / 0.02) * math.exp(-t * 2.2)
        out.append(vol * env * (math.sin(2 * math.pi * freq * t) + 0.2 * math.sin(4 * math.pi * freq * t)))
    return out


def kick(vol):
    out, phase = [], 0.0
    for i in range(int(0.35 * RATE)):
        t = i / RATE
        phase += 2 * math.pi * (48 + 70 * math.exp(-t * 30)) / RATE
        out.append(vol * math.exp(-t * 9) * math.sin(phase))
    return out


def noise_hit(dur, decay, vol, cutoff):
    raw = [random.uniform(-1, 1) * math.exp(-(i / RATE) * decay) for i in range(int(dur * RATE))]
    return [vol * s for s in lowpass(raw, cutoff)]


def music():
    bpm = 72
    beat = 60 / bpm
    bars = 8
    total = int(bars * 4 * beat * RATE)
    mix = [0.0] * total
    swing = beat * 0.58  # lazy swung eighth
    # Fmaj9 - Em7 - Dm9 - Cmaj7, two bars each.
    chords = [
        (41, [57, 60, 64, 67]),
        (40, [55, 59, 62, 67]),
        (38, [53, 57, 60, 64]),
        (36, [52, 55, 59, 64]),
    ]
    melody = [None, 72, None, 69, 67, None, 64, None, None, 67, None, 64, 62, None, 60, None]
    for bar in range(bars):
        root, chord = chords[(bar // 2) % 4]
        t0 = bar * 4 * beat
        for hit, vol in ((0.0, 0.16), (2 * beat + swing, 0.10)):
            for k, n in enumerate(chord):
                # Slight strum so the chord feels played by hand.
                add(mix, int((t0 + hit + k * 0.018) * RATE), keys(note(n), 2.6, vol), loop=True)
        add(mix, int(t0 * RATE), bass(note(root), 1.6, 0.35), loop=True)
        add(mix, int((t0 + 2 * beat + swing) * RATE), bass(note(root + 7), 1.0, 0.25), loop=True)
        add(mix, int(t0 * RATE), kick(0.5), loop=True)
        add(mix, int((t0 + 2 * beat + swing) * RATE), kick(0.35), loop=True)
        for b in (1, 3):
            add(mix, int((t0 + b * beat) * RATE), noise_hit(0.25, 18, 0.18, 2500), loop=True)
        for e in range(8):
            off = (e // 2) * beat + (swing if e % 2 else 0)
            add(mix, int((t0 + off) * RATE), noise_hit(0.05, 70, 0.05 if e % 2 else 0.035, 6000), loop=True)
        for step in range(2):
            n = melody[(bar % 8) * 2 + step]
            if n:
                add(mix, int((t0 + step * 2 * beat + beat) * RATE), keys(note(n), 2.0, 0.09), loop=True)
    mix = lowpass(mix, 3200)
    # Vinyl: soft hiss and the odd crackle.
    for i in range(total):
        mix[i] += random.uniform(-1, 1) * 0.004
        if random.random() < 0.0004:
            mix[i] += random.choice((-1, 1)) * random.uniform(0.02, 0.06)
    return mix


def blip(f_start, f_end, dur, vol, decay, harmonic=0.3):
    out, phase = [], 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        f = f_start + (f_end - f_start) * min(1.0, t / (dur * 0.5))
        phase += 2 * math.pi * f / RATE
        env = min(1.0, t / 0.004) * math.exp(-t * decay)
        out.append(vol * env * (math.sin(phase) + harmonic * math.sin(2 * phase)))
    return out


def mixdown(*parts):
    n = max(len(p) for p in parts)
    out = [0.0] * n
    for p in parts:
        for i, v in enumerate(p):
            out[i] += v
    return out


def wood_tap(freq, vol):
    return mixdown(blip(freq, freq * 0.9, 0.18, vol, 30, 0.5), noise_hit(0.03, 120, vol * 0.4, 3000))


def rain(seconds=12.0, fade=1.0):
    """Soft rain loop: filtered noise that breathes slowly, plus a few drips."""
    total = int((seconds + fade) * RATE)
    raw = [random.uniform(-1, 1) for _ in range(total)]
    low = lowpass(raw, 900)
    high = lowpass(raw, 4000)
    out = []
    for i in range(total):
        t = i / RATE
        swell = 0.8 + 0.2 * math.sin(2 * math.pi * t / seconds * 2) * math.sin(2 * math.pi * t / seconds * 3 + 1)
        out.append(swell * (low[i] * 1.6 + (high[i] - low[i]) * 0.35))
    for _ in range(int(seconds * 3)):
        start = random.randint(0, total - int(0.1 * RATE))
        f = random.uniform(1800, 3200)
        add(out, start, blip(f, f * 0.7, 0.06, random.uniform(0.05, 0.12), 60, 0.0))
    # Crossfade the tail into the head so the loop has no seam.
    n = int(seconds * RATE)
    k = int(fade * RATE)
    for i in range(k):
        w = i / k
        out[i] = out[i] * w + out[n + i] * (1 - w)
    return out[:n]


write_wav("lofi_loop.wav", music(), peak=0.6)
write_wav("pick.wav", blip(520, 700, 0.18, 1.0, 22), peak=0.5)
write_wav("place.wav", mixdown(wood_tap(220, 1.0), [0.0] * int(0.03 * RATE) + keys(note(79), 0.6, 0.35)), peak=0.55)
write_wav("move_tick.wav", wood_tap(900, 1.0), peak=0.25)
write_wav("rotate.wav", mixdown(noise_hit(0.22, 14, 0.5, 1800), blip(400, 560, 0.2, 0.6, 18)), peak=0.45)
write_wav("remove.wav", blip(700, 300, 0.3, 1.0, 12), peak=0.45)
write_wav("rain_loop.wav", rain(), peak=0.5)


def water_pour(seconds=1.2):
    """Gentle pour: bubbly filtered noise that swells and fades, plus drips."""
    total = int(seconds * RATE)
    noise = lowpass([random.uniform(-1, 1) for _ in range(total)], 1400)
    out = []
    for i in range(total):
        t = i / RATE
        env = min(1.0, t / 0.15) * max(0.0, 1 - (t - 0.7) / 0.5) if t > 0.7 else min(1.0, t / 0.15)
        burble = 0.6 + 0.4 * math.sin(2 * math.pi * 23 * t + math.sin(2 * math.pi * 3 * t) * 4)
        out.append(noise[i] * env * burble)
    for _ in range(7):
        f = random.uniform(900, 1600)
        add(out, random.randint(int(0.2 * RATE), total - int(0.1 * RATE)), blip(f, f * 1.4, 0.07, 0.25, 45, 0.0))
    return out


write_wav("water.wav", water_pour(), peak=0.45)
write_wav("toggle.wav", mixdown(blip(1200, 1100, 0.05, 1.0, 80, 0.2), blip(1800, 1700, 0.04, 0.5, 90, 0.0)), peak=0.35)
write_wav("coin.wav", mixdown(blip(988, 988, 0.12, 0.8, 18, 0.3), [0.0] * int(0.07 * RATE) + blip(1318, 1318, 0.3, 0.8, 12, 0.3)), peak=0.4)


def footsteps(count=4, gap=0.34):
    """Soft steps on a wooden floor: a muffled thump and a little scuff each."""
    total = int((count * gap + 0.4) * RATE)
    out = [0.0] * total
    for i in range(count):
        start = int((i * gap + random.uniform(-0.02, 0.02)) * RATE)
        vol = 0.8 if i % 2 == 0 else 0.65
        add(out, start, mixdown(blip(95, 60, 0.16, vol, 26, 0.2), noise_hit(0.09, 45, vol * 0.5, 900)))
    return out


def chime():
    """Little rising arpeggio for an achievement."""
    parts = []
    for i, n in enumerate([72, 76, 79, 84]):
        parts.append([0.0] * int(i * 0.11 * RATE) + keys(note(n), 1.2, 0.5))
    return mixdown(*parts)


write_wav("footsteps.wav", footsteps(), peak=0.4)
write_wav("achievement.wav", chime(), peak=0.45)


def purr(seconds=1.6):
    """Cat purr: low rumble pulsing about 25 times a second, breathing in and out."""
    total = int(seconds * RATE)
    noise = lowpass([random.uniform(-1, 1) for _ in range(total)], 320)
    out = []
    for i in range(total):
        t = i / RATE
        pulse = 0.5 + 0.5 * math.sin(2 * math.pi * 26 * t)
        breath = 0.55 + 0.45 * math.sin(2 * math.pi * t / 0.8 - math.pi / 2)
        env = min(1.0, t / 0.1) * min(1.0, (seconds - t) / 0.2)
        out.append(env * breath * (noise[i] * 2.2 * pulse + 0.25 * math.sin(2 * math.pi * 52 * t) * pulse))
    return out


def meow():
    """A short, soft "mrrp?" with a rising then falling pitch."""
    dur = 0.45
    out, phase = [], 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        f = 520 + 260 * math.sin(math.pi * t / dur) - 120 * (t / dur)
        phase += 2 * math.pi * f / RATE
        env = min(1.0, t / 0.04) * max(0.0, 1 - t / dur) ** 0.6
        out.append(env * (math.sin(phase) + 0.35 * math.sin(2 * phase) + 0.15 * math.sin(3 * phase)))
    return lowpass(out, 2600)


write_wav("purr.wav", purr(), peak=0.45)
write_wav("meow.wav", meow(), peak=0.35)


def doorbell():
    """Soft two-note door chime for an arriving visitor."""
    return mixdown(keys(note(76), 1.4, 0.6), [0.0] * int(0.42 * RATE) + keys(note(72), 1.6, 0.6))


write_wav("doorbell.wav", doorbell(), peak=0.4)
