// Time-stretch granulator
// Granular time stretching over an internal buffer: a scan pointer moves
// through a short generated phrase at an adjustable speed (slower than the
// original to stretch it, zero to freeze it, negative to play it backwards),
// and four overlapping grains read the buffer where the pointer is when they
// start. Because each grain plays at its own pitch ratio, the speed of the
// phrase and its pitch are independent. Small random offsets of the grain
// start positions smooth out the periodic grain pattern.
//
// Signal flow: buffer (rdtable, filled at init with an 8-note phrase)
//              scan pointer (speed) -> 4 grains latch the pointer at their
//              start -> read at the pitch ratio -> Hann window
//              -> even grains left, odd grains right -> stereo output
// Techniques: rdtable filled at init from ba.time, os.lf_sawpos for the
// grain phases, a wrapping scan pointer written with ~ that also runs
// backwards, ba.latch, it.interpolate_linear between two table reads,
// no.noises for the position jitter.

declare name "Time-Stretch Granulator";
declare description "Granular time stretching of an internal phrase: independent speed and pitch, freeze and reverse";
declare category "synthesizers/granular";
declare tags "granular, time stretch, freeze, pitch shift, rdtable, scan";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

speed   = hslider("[0]Speed", 0.25, -2, 2, 0.01) : si.smoo;
pitch   = hslider("[1]Pitch [unit:st]", 0, -24, 24, 0.1) : si.smoo;
grainMs = hslider("[2]Grain Size [unit:ms]", 80, 20, 300, 1);
jitter  = hslider("[3]Jitter [unit:ms]", 10, 0, 100, 1);
level   = hslider("[4]Level", 0.8, 0, 1, 0.01) : si.smoo;

//----------------------------- the phrase ----------------------------------
size = 131072;   // samples, about 3 s at 44.1 kHz
noteLen = size / 8;

// eight plucked notes on a pentatonic scale, each a decaying 5-harmonic tone
phrase = sum(h, 5, sin(2 * ma.PI * f * (h + 1) * t) / (h + 1)) * env * 0.5
with {
    i = ba.time;
    t = i / 44100;
    n = int(i / noteLen);
    degree = (n * 3) % 5;                   // walks over the scale
    semis = (0, 2, 4, 7, 9) : ba.selectn(5, degree);
    f = 196 * ba.semi2ratio(semis + 12 * (n >= 4));
    u = fmod(i, noteLen) / noteLen;          // 0 to 1 inside the note
    env = min(u * 200, 1) * exp(-5 * u);
};

read(x) = it.interpolate_linear(fr, rd(i0), rd(i0 + 1))
with {
    xw = x - size * floor(x / size);         // wrap into [0, size)
    i0 = int(xw);
    fr = xw - i0;
    rd(k) = rdtable(size, phrase, int(k) % size);
};

//----------------------------- scan and grains ------------------------------
// scan pointer in samples, moving `speed` samples per sample, wrapping
scan = (+(speed) : wrap) ~ _
with { wrap(x) = x - size * floor(x / size); };

G = 4;
grainLen = grainMs * ma.SR / 1000;
ratio = ba.semi2ratio(pitch);
master = os.lf_sawpos(1000 / grainMs);

grain(k) = read(start + phase * grainLen * ratio) * window
with {
    phase = ma.frac(master + k / G);
    begins = phase < phase';
    offset = no.noises(G, k) * jitter * ma.SR / 1000;
    start = scan + offset : ba.latch(begins);
    window = 0.5 - 0.5 * cos(2 * ma.PI * phase);
};

// even grains to the left, odd grains to the right; each side sums 2 windows
process = par(k, G, grain(k)) : ro.interleave(2, 2) : (+, +) : par(c, 2, *(level));
