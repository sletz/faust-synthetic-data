// Freeze (infinite sustain)
// Records the input continuously into a circular buffer. When Freeze is
// switched on, recording stops and the last fraction of a second is played
// over and over by two read heads half a loop apart, each faded in and out by
// a Hann window, so the loop has no audible seam: a note or chord held
// forever. Switched off, the effect is transparent.
//
// Signal flow: input -> rwtable (write head stops while frozen)
//              -> 2 windowed read heads over the last L samples -> sum
//              -> crossfade with the dry input
// Techniques: two rwtable buffers written identically (one per read head),
// a write counter built with ~ and %, a spare table cell that absorbs the
// writes while frozen, ba.latch to capture the write position on the rising
// edge of Freeze, a phasor (os.lf_sawpos) driving the heads, sin^2 windows,
// si.smoo for a click-free switch.

declare name "Freeze";
declare description "Infinite-sustain freeze: loops the last fraction of a second with two crossfaded read heads";
declare category "effects/pitch-and-time";
declare tags "freeze, sustain, rwtable, loop, crossfade, drone";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

freeze   = checkbox("[0]Freeze");
loopMs   = hslider("[1]Loop length [unit:ms]", 250, 50, 1000, 1);
dryHeld  = hslider("[2]Input while frozen", 0, 0, 1, 0.01) : si.smoo;
level    = hslider("[3]Frozen level [unit:dB]", 0, -24, 6, 0.1) : ba.db2linear : si.smoo;

N = 65536; // buffer size in samples, about 1.4 s at 48 kHz

loopLength = int(loopMs * 0.001 * ma.SR);

// The write counter advances only while the input is being recorded.
writePos = (+(1 - freeze) : %(N)) ~ _;

// While frozen every write goes to cell N, outside the circular buffer.
writeIndex = select2(freeze, writePos, N);

// The loop is the last loopLength samples written before Freeze.
loopStart = writePos : ba.latch(freeze);

// A read head at phase p of the loop, with its Hann gain.
head(p, x) = rwtable(N + 1, 0.0, writeIndex, x, readIndex) * sin(ma.PI * p) ^ 2
with {
    readIndex = (loopStart - loopLength + int(p * loopLength) + N) % N;
};

phase = os.lf_sawpos(ma.SR / max(1, loopLength));

frozen(x) = head(phase, x) + head(ma.frac(phase + 0.5), x);

// fade between live and frozen sound
process(x) = x * (1 - f + f * dryHeld) + frozen(x) * f * level
with {
    f = freeze : si.smoo;
};
