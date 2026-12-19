#!/usr/bin/env python3
"""Write the sound files used by the soundfile examples of this folder.

arpeggio.wav: 2 s, 44.1 kHz, 16-bit mono. Four plucked notes (A3, C#4, E4,
A4, MIDI keys 57, 61, 64, 69), one in each 0.5 s slot, each a sum of
decaying harmonics faded out over the last 50 ms of its slot. A sampler can
use the slots as four zones of a multisample; a granular player gets
attacks, pitches and decays to work with.

Run from anywhere: python3 make-sounds.py (writes next to this script).
"""

import math
import os
import struct
import wave

SR = 44100
DUR = 2.0
NOTES = [220.0, 277.18, 329.63, 440.0]   # A major arpeggio
STEP = 0.5                                # seconds per note (slot)
FADE = 0.05                               # fade-out at the end of a slot


def pluck(t, f):
    # harmonics k = 1..8, amplitude 1/k, the higher ones decaying faster
    s = 0.0
    for k in range(1, 9):
        s += math.sin(2 * math.pi * f * k * t) / k * math.exp(-t * (3 + 2 * k))
    return s


def main():
    n = int(SR * DUR)
    data = [0.0] * n
    for i, f in enumerate(NOTES):
        start = int(i * STEP * SR)
        slot = int(STEP * SR)
        for j in range(slot):
            t = j / SR
            fade = min(1.0, (STEP - t) / FADE)
            data[start + j] = pluck(t, f) * fade
    peak = max(abs(x) for x in data)
    scale = 0.5 / peak                      # peak at -6 dBFS
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "arpeggio.wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(round(x * scale * 32767))) for x in data))
    print("wrote", path)


if __name__ == "__main__":
    main()
