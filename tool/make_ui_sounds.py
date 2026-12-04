"""Synthesizes the app's UI sounds into android/app/src/main/res/raw (run: python tool/make_ui_sounds.py).

Soft, short and tonal on purpose: a study app should sound calm. Each sound is a sum of sine
partials with a fast attack and an exponential decay, then faded at the edges so it never clicks.

Levels are set against Android's own UI sounds (Effect_Tick, Lock) as heard through a phone
speaker, which reproduces little below ~500 Hz: the frequent tap sits near the system tick, the
answer sounds a few dB above it. Every fundamental stays above 500 Hz so no sound vanishes on a phone.
"""

import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "android/app/src/main/res/raw"


def bell(freq, start, length, tau, amp, partials=((1, 1.0), (2.0, 0.3), (3.01, 0.1)), glide=0.0):
    """One struck tone: partials decaying exponentially; glide bends the pitch down a little."""
    t = np.arange(int(length * SR)) / SR
    pitch = freq * (1 - glide * (1 - np.exp(-t / 0.03)))
    phase = 2 * np.pi * np.cumsum(pitch) / SR
    wave_ = sum(a * np.sin(phase * ratio) for ratio, a in partials)
    attack = np.minimum(1, t / 0.002)
    out = np.zeros(int((start + length) * SR))
    out[int(start * SR):int(start * SR) + len(t)] = amp * attack * np.exp(-t / tau) * wave_
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    total = np.zeros(n)
    for p in parts:
        total[: len(p)] += p
    fade = min(len(total), int(0.004 * SR))
    total[-fade:] *= np.linspace(1, 0, fade)
    return total


def write(name, samples):
    peak = np.max(np.abs(samples))
    assert 0 < peak <= 1.0, f"{name} clips ({peak:.2f})"
    data = (samples * 32767).astype("<i2").tobytes()
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(data)
    print(f"{name}.wav  {len(samples) / SR * 1000:.0f} ms  peak {peak:.2f}")


OUT.mkdir(parents=True, exist_ok=True)
# Tap: a soft glassy tick for pressed cards and buttons.
write("ui_tap", mix(bell(1760, 0, 0.05, 0.009, 0.19, ((1, 1.0), (1.5, 0.35)))))
# Select: a short pluck for choices (segments, options, answers).
write("ui_select", mix(bell(1046.5, 0, 0.11, 0.03, 0.21, ((1, 1.0), (2.0, 0.22)), glide=0.03)))
# Correct: two rising bell notes, a fifth apart (E6 then B6).
write("ui_correct", mix(bell(1318.5, 0, 0.42, 0.13, 0.215), bell(1975.5, 0.075, 0.42, 0.16, 0.18)))
# Wrong: two soft notes falling a minor third (G5 to E-flat 5); gentle, not a buzzer.
write("ui_wrong", mix(bell(784, 0, 0.3, 0.09, 0.25, ((1, 1.0), (2.0, 0.15))),
                      bell(622.3, 0.085, 0.34, 0.11, 0.25, ((1, 1.0), (2.0, 0.15)))))
# Shimmer: a light rising arpeggio for touching the helix (C6 E6 G6 C7).
write("ui_shimmer", mix(*(bell(f, i * 0.045, 0.5, 0.12, 0.12) for i, f in enumerate((1046.5, 1318.5, 1568, 2093)))))
