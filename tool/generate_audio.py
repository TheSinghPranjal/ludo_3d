"""Synthesises the game's original sound effects and music loop.

Run from the project root:  python3 tool/generate_audio.py
Outputs 16-bit mono WAV files into assets/audio/. All sounds are generated
procedurally, so the project carries no third-party audio licences.
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t(dur):
    return np.linspace(0, dur, int(SR * dur), endpoint=False)


def env(n, attack=0.005, release=0.08):
    e = np.ones(n)
    a = min(n, max(1, int(SR * attack)))
    r = min(n, max(1, int(SR * release)))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def tone(freq, dur, kind="sine", vol=0.5, decay=6.0):
    x = t(dur)
    if callable(freq):
        phase = 2 * np.pi * np.cumsum(freq(x)) / SR
    else:
        phase = 2 * np.pi * freq * x
    if kind == "sine":
        y = np.sin(phase)
    elif kind == "tri":
        y = 2 / np.pi * np.arcsin(np.sin(phase))
    else:  # soft square
        y = np.tanh(3 * np.sin(phase))
    return y * vol * np.exp(-decay * x) * env(len(x))


def noise(dur, vol=0.4, decay=20.0, lowpass=0.2):
    x = t(dur)
    n = rng.uniform(-1, 1, len(x))
    out = np.zeros_like(n)
    acc = 0.0
    for i, v in enumerate(n):
        acc += lowpass * (v - acc)
        out[i] = acc
    return out * vol * np.exp(-decay * x) * env(len(x), 0.001, 0.02)


def mix(*parts, offsets=None):
    offsets = offsets or [0] * len(parts)
    length = max(int(o * SR) + len(p) for p, o in zip(parts, offsets))
    out = np.zeros(length)
    for p, o in zip(parts, offsets):
        s = int(o * SR)
        out[s:s + len(p)] += p
    return out


def save(name, y):
    y = y / max(1e-6, np.max(np.abs(y))) * 0.85
    data = (y * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name)


def main():
    os.makedirs(OUT, exist_ok=True)
    # Dice rattling: a string of short wooden clicks.
    clicks = [noise(0.035, 0.6, 60, 0.5) + tone(900 + 300 * rng.random(), 0.035, vol=0.3, decay=80)
              for _ in range(9)]
    save("dice_roll.wav", mix(*clicks, offsets=[i * 0.06 + rng.random() * 0.02 for i in range(9)]))
    save("dice_land.wav", mix(noise(0.08, 0.7, 40, 0.3), tone(180, 0.12, vol=0.6, decay=30)))
    save("pawn_jump.wav", tone(lambda x: 420 + 900 * x / 0.12, 0.12, "tri", 0.4, 18))
    save("pawn_land.wav", mix(tone(150, 0.09, vol=0.6, decay=40), noise(0.05, 0.3, 70, 0.15)))
    save("six_rolled.wav", mix(*[tone(f, 0.22, "tri", 0.45, 9) for f in (523, 659, 784, 1046)],
                                offsets=[0, 0.07, 0.14, 0.21]))
    save("capture.wav", mix(tone(lambda x: 700 - 1800 * x, 0.32, "square", 0.35, 5),
                            noise(0.15, 0.5, 25, 0.25)))
    save("token_home.wav", mix(*[tone(f, 0.5, "sine", 0.4, 5) for f in (784, 988, 1175, 1568)],
                               offsets=[0, 0.08, 0.16, 0.24]))
    save("turn_change.wav", mix(tone(660, 0.18, vol=0.4, decay=14), tone(880, 0.25, vol=0.35, decay=12),
                                offsets=[0, 0.09]))
    save("button_click.wav", mix(tone(1200, 0.05, vol=0.4, decay=70), noise(0.02, 0.2, 120, 0.6)))
    fanfare = [(523, 0), (659, 0.12), (784, 0.24), (1046, 0.36), (784, 0.52), (1046, 0.64)]
    save("victory.wav", mix(*[tone(f, 0.6 if i == 5 else 0.25, "tri", 0.45, 3 if i == 5 else 8)
                              for i, (f, _) in enumerate(fanfare)], offsets=[o for _, o in fanfare]))
    save("defeat.wav", mix(*[tone(f, 0.35, "tri", 0.4, 5) for f in (523, 466, 415, 349)],
                           offsets=[0, 0.22, 0.44, 0.66]))

    # Gentle 8-bar background loop (C - Am - F - G), plucked arpeggios + soft bass.
    bpm = 96
    beat = 60 / bpm
    chords = [(261.6, 329.6, 392.0), (220.0, 261.6, 329.6), (174.6, 220.0, 261.6), (196.0, 246.9, 293.7)] * 2
    parts, offs = [], []
    for bar, chord in enumerate(chords):
        base = bar * 4 * beat
        parts.append(tone(chord[0] / 2, 4 * beat, "sine", 0.25, 0.8))
        offs.append(base)
        pattern = [0, 1, 2, 1, 0, 2, 1, 2]
        for i, idx in enumerate(pattern):
            parts.append(tone(chord[idx] * 2, beat * 0.9, "tri", 0.12, 5))
            offs.append(base + i * beat / 2)
    loop = mix(*parts, offsets=offs)[: int(SR * 32 * beat)]
    save("music_garden.wav", loop)


if __name__ == "__main__":
    main()
