#!/usr/bin/env python3
"""Render the test sounds of the demo page, with programs of the corpus.

Writes web/sounds/*.flac: loops of 8 s (four bars at 120 bpm, on the chords
Am F C G), which the page sends to the effects, and which stay together when a
mixer takes several of them; and the recording of the program that cannot run
in a browser. Nothing is sampled from elsewhere: every sound is a rendering of
an example, under the licence of the corpus.

A loop is played twice and its second turn is kept, so that it starts with
the end of its own tail and has no seam.

Needs faustprobe and flac. Usage: scripts/make_web_sounds.py [NAME...]
"""

import os
import subprocess
import sys
import tempfile

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "web", "sounds")
SR = 44100
LOOP = 8 * SR
PEAK = 0.5                  # -6 dBFS: the level the thresholds of the effects expect

CHORDS = [(57, 60, 64), (53, 57, 60), (55, 60, 64), (55, 59, 62)]   # Am F C G


def arpeggio():
    for bar, (a, b, c) in enumerate(CHORDS):
        bass = (45, 41, 48, 43)[bar]
        for k, n in enumerate((bass, a, b, c, b + 12 if bar % 2 else a + 12, c, b, a)):
            yield 2 * bar + k * 0.25, n, 95 if k == 0 else 70, 0.9 if k == 0 else 0.6


def riff():
    for bar, root in enumerate((45, 41, 48, 43)):
        for t, d in ((0, 0.4), (0.5, 0.15), (0.75, 0.4), (1.25, 0.15), (1.5, 0.45)):
            for n in (root, root + 7, root + 12):
                yield 2 * bar + t, n, 100 if d > 0.2 else 75, d


def comping():
    for bar, chord in enumerate(CHORDS):
        for t, d, v in ((0, 0.7, 90), (0.75, 0.2, 65), (1.25, 0.6, 75)):
            for n in chord:
                yield 2 * bar + t, n + 12 if n < 57 else n, v, d


def bassline():
    for bar, root in enumerate((33, 29, 36, 31)):
        for t, n, d, v in ((0, 0, 0.4, 110), (0.5, 0, 0.2, 80), (0.75, 12, 0.2, 95),
                           (1.25, 7, 0.2, 80), (1.5, 10, 0.2, 80), (1.75, 12, 0.2, 90)):
            yield 2 * bar + t, root + n, v, d


def held():
    for bar, chord in enumerate(CHORDS):
        for n in chord:
            yield 2 * bar, n, 90, 1.9


def tune():
    for t, n, d in ((0, 69, 0.9), (1, 72, 0.45), (1.5, 71, 0.45), (2, 69, 1.4), (3.5, 67, 0.4),
                    (4, 67, 0.9), (5, 72, 0.9), (6, 71, 0.9), (7, 67, 0.7)):
        yield t, n, 95, d


def sung():
    for t, n, _, d in tune():
        yield t, n - 12, 95, d


VOWELS = [(0, 0), (1, 1), (1.5, 2), (2, 3), (3.5, 1), (4, 0), (5, 4), (6, 2), (7, 0)]

SOUNDS = {
    # name: (program, notes, controls, controls that change with time)
    "drums": ("synthesizers/drums/drum-machine", None, {"Tempo": 120}, {}),
    "guitar": ("physical-models/strings/nylon-guitar", arpeggio, {}, {}),
    "riff": ("physical-models/strings/extended-karplus-strong", riff,
             {"Damping": 0.3, "Pick_position": 0.12}, {}),
    "keys": ("synthesizers/fm-and-pm/fm-electric-piano", comping, {}, {}),
    "bass": ("physical-models/strings/scanned-slap-bass", bassline, {}, {}),
    "synth": ("synthesizers/oscillators/supersaw", held, {"Release": 0.15}, {}),
    "voice": ("synthesizers/voice-and-formant/singing-voice", sung,
              {"Voice_Type": 1, "Vibrato_Delay": 0.3}, {"Vowel": VOWELS}),
    "trumpet": ("physical-models/winds-and-brass/lip-reed-trumpet", tune, {}, {}),
}


def render(program, frames, args):
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "x.npy")
        subprocess.run(["faustprobe", "--double", "--quiet", "--sr", str(SR), "-n", str(frames),
                        "--in", "zero", "--out", out, *args,
                        os.path.join(ROOT, "examples", program + ".dsp")],
                       check=True, stdout=subprocess.DEVNULL)
        return np.load(out)


def write(name, x):
    x = x * PEAK / np.abs(x).max()
    dither = np.random.default_rng(1).triangular(-1, 0, 1, x.shape)
    pcm = np.clip(np.round(x * 32767 + dither), -32768, 32767).astype("<i2")
    path = os.path.join(OUT, name + ".flac")
    subprocess.run(["flac", "--best", "--silent", "--force", "--no-padding", "--force-raw-format",
                    "--endian=little", "--sign=signed", "--bps=16", "--sample-rate=%d" % SR,
                    "--channels=%d" % pcm.shape[1], "-o", path, "-"], input=pcm.tobytes(), check=True)
    print("%-20s %d x %.1f s  %4d kB" % (name, pcm.shape[1], len(pcm) / SR, os.path.getsize(path) // 1024))


def loop(name):
    program, notes, controls, moves = SOUNDS[name]
    args = [a for k, v in controls.items() for a in ("--set", "%s=%g" % (k, v))]
    for path, points in moves.items():
        args += [a for turn in (0, 1) for t, v in points
                 for a in ("--at", str(int((t + 8 * turn) * SR)), "%s=%g" % (path, v))]
    if notes:
        args += ["--nvoices", "1" if name == "trumpet" else "12"]
        args += [a for turn in (0, 1) for t, n, v, d in notes()
                 for a in ("--note", "%d:%d@%d..%d" % (n, v, (t + 8 * turn) * SR, (t + 8 * turn + d) * SR))]
    x = render(program, 2 * LOOP, args)[LOOP:]
    if x.shape[1] == 2 and np.abs(x[:, 0] - x[:, 1]).max() < 1e-6:
        x = x[:, :1]
    write(name, x)


def recording():
    """foreign-functions.dsp, its modulation index going up and down."""
    args = []
    for k in range(200):
        index = 4 - 4 * np.cos(2 * np.pi * k / 200)
        args += ["--at", str(k * 10 * SR // 200), "Modulation_index=%.3f" % index]
    x = render("utilities/foreign-functions", 10 * SR, args)
    ramp = np.minimum(1, np.minimum(np.arange(len(x)), len(x) - np.arange(len(x))) / (0.05 * SR))
    write("foreign-functions", x * ramp[:, None])


if __name__ == "__main__":
    names = sys.argv[1:] or [*SOUNDS, "foreign-functions"]
    if any(n.startswith("-") for n in names) or set(names) - {*SOUNDS, "foreign-functions"}:
        sys.exit(__doc__)
    os.makedirs(OUT, exist_ok=True)
    for n in names:
        recording() if n == "foreign-functions" else loop(n)
