"""The "Magic Charm" theme of Botanical Haven (all original, synthesised):
a warm, fairy-tale loop in D Lydian (the raised fourth, G#, gives the
floating "magic" colour) with pentatonic melodies:
    crystal celesta, soft harp arpeggios, an airy detuned pad and little
    chimes, all in a gentle hall reverb.

    music_magic_charm_day.wav    72 bpm, bright and twinkling
    music_magic_charm_night.wav  58 bpm, lower and softer, more pad and bells
    charm_shimmer.wav            a rising pentatonic shimmer played over the
                                 music when a charm or a rare bloom happens

Run:  python tools/generate_magic_charm_music.py
"""
import importlib.util
import math
import random
from pathlib import Path

_spec = importlib.util.spec_from_file_location("wiz", Path(__file__).resolve().parent / "generate_wizard_audio.py")
wiz = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(wiz)
RATE, note, add, bell, pluck, lowpass, write_wav = wiz.RATE, wiz.note, wiz.add, wiz.bell, wiz.pluck, wiz.lowpass, wiz.write_wav
random.seed(23)

# D Lydian: D E F# G# A B C#. Lydian colour chords, 8 bars.
CHORDS = [[62, 66, 69, 73], [64, 68, 71, 62], [62, 66, 69, 73], [64, 68, 71, 62],
          [59, 62, 66, 69], [61, 64, 68, 71], [54, 57, 61, 64], [64, 68, 71, 74]]
# The melody keeps to the D major pentatonic, with a G# glint now and then.
PENTA = [62, 64, 66, 69, 71, 74, 76, 78, 81, 83]


def airy_pad(freqs, dur, gain=0.16):
    """Two detuned voices per note, a slow swell and a breathing filter."""
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        env = min(1.0, t / 1.6) * min(1.0, (dur - t) / 1.6)
        breath = 0.75 + 0.25 * math.sin(2 * math.pi * 0.18 * t)
        s = 0.0
        for k, f in enumerate(freqs):
            s += math.sin(2 * math.pi * f * 1.003 * t + k) + 0.8 * math.sin(2 * math.pi * f * 0.997 * t + 2 * k)
            s += 0.25 * math.sin(2 * math.pi * f * 2.0 * t + k)
        out.append(s * env * breath * gain / (len(freqs) * 2))
    return lowpass(out, 0.35)


def chime(freq, dur=2.6):
    return bell(freq, dur, 1.4, ((1, 1.0), (2.76, 0.4), (5.4, 0.2), (8.93, 0.08)))


def celesta(freq, dur=2.0):
    return bell(freq, dur, 2.2, ((1, 1.0), (2.0, 0.35), (3.01, 0.16), (4.0, 0.06)))


def reverb(dry, wet=0.32, size=1.0):
    """A small Schroeder hall: four combs and two all-passes. The buffer is
    processed twice in a row so the tail wraps round and the loop is seamless."""
    n = len(dry)
    src = dry + dry
    combs = [int(RATE * d * size) for d in (0.0297, 0.0371, 0.0411, 0.0437)]
    acc = [0.0] * len(src)
    for delay in combs:
        buf = [0.0] * delay
        idx = 0
        fb = 0.8
        for i, x in enumerate(src):
            y = buf[idx]
            buf[idx] = x + y * fb
            acc[i] += y
            idx = (idx + 1) % delay
    out = [a * 0.25 for a in acc]
    for delay, g in ((int(RATE * 0.005), 0.7), (int(RATE * 0.0017), 0.7)):
        buf = [0.0] * delay
        idx = 0
        res = []
        for x in out:
            y = buf[idx]
            v = x + y * g
            buf[idx] = v
            res.append(y - v * g)
            idx = (idx + 1) % delay
        out = res
    tail = out[n:]
    return [d * (1 - wet) + w * wet for d, w in zip(dry, tail)]


def theme(bpm, night=False):
    beat = 60 / bpm
    bars = len(CHORDS)
    total = int(bars * 4 * beat * RATE)
    buf = [0.0] * total
    arps = [[0, 1, 2, 3, 2, 1, 2, 3], [0, 2, 1, 3, 2, 3, 1, 2]]
    for bar, chord in enumerate(CHORDS):
        start = int(bar * 4 * beat * RATE)
        shift = -12 if night else 0
        # Airy pad under the bar.
        add(buf, start, airy_pad([note(n - 12 + shift) for n in chord[:3]], 4 * beat + 0.8, 0.24 if night else 0.18), 1.0, wrap=True)
        # Harp: a soft rolled arpeggio from the bass.
        roll = [chord[0] - 24, chord[0] - 12, chord[1] - 12, chord[2] - 12]
        for k, n in enumerate(roll):
            add(buf, start + int(k * beat * 0.25 * RATE), pluck(note(n), 3.0, 0.3, 0.998), 0.42, wrap=True)
        if not night:
            add(buf, start + int(2 * beat * RATE), pluck(note(chord[2] - 12), 2.2, 0.35, 0.997), 0.3, wrap=True)
        # Crystal celesta: eighth-note sparkles by day, quarter notes at night.
        tones = chord + [chord[0] + 12]
        step = 1.0 if night else 0.5
        for k, p in enumerate(arps[bar % 2][:: 2 if night else 1]):
            n = tones[p] + (12 if not night else 0)
            add(buf, start + int(k * beat * step * RATE), celesta(note(n), 2.2), 0.22 if not night else 0.16, wrap=True)
        # A pentatonic melody phrase every other bar.
        if bar % 2 == 0:
            phrase = random.sample(PENTA[2:8], 3)
            for k, n in enumerate(phrase):
                add(buf, start + int((1.5 + k * 0.75) * beat * RATE), celesta(note(n + (12 if not night else 0)), 2.4), 0.2, wrap=True)
        # Little chimes, more of them at night; the Lydian G# glints.
        if bar % 4 == 3 or (night and bar % 2 == 1):
            for k, n in enumerate((80, 83, 86) if not night else (68, 76, 80)):
                add(buf, start + int((3 + k * 0.18) * beat * RATE), chime(note(n)), 0.12, wrap=True)
    return reverb(lowpass(buf, 0.6 if not night else 0.45), wet=0.36 if not night else 0.45, size=1.0 if not night else 1.3)


def shimmer():
    buf = [0.0] * int(2.6 * RATE)
    for k, n in enumerate((74, 76, 78, 80, 81, 83, 86, 88, 90)):
        add(buf, int(k * 0.06 * RATE), chime(note(n), 1.8), 0.35)
    return reverb(buf, wet=0.4)


if __name__ == "__main__":
    write_wav("music_magic_charm_day.wav", theme(72), 0.6)
    write_wav("music_magic_charm_night.wav", theme(58, night=True), 0.55)
    write_wav("charm_shimmer.wav", shimmer(), 0.6)
