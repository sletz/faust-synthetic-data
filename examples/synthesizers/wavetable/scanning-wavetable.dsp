// Scanning wavetable
// A wavetable of 32 frames, computed at start-up, in which a resonant peak
// travels up the harmonic series: frame 0 has a peak on the 2nd harmonic,
// frame 31 on the 30th. Scanning through the frames sounds like sweeping a
// resonant filter, but without any filter: each frame is a fixed spectrum.
// The scan position is driven by a triangle LFO and an envelope; the left and
// right channels read the table at slightly different positions for a wide,
// moving stereo image.
//
// Signal flow: init: 32 frames x 512 samples, harmonic amplitudes 1/k plus a
//              Gaussian peak whose center moves with the frame -> rdtable
//              run: phasor -> scan position (knob + LFO + envelope, offset
//              per channel) -> bilinear read (between frames and between
//              samples) -> ADSR -> gain
// Techniques: rdtable holding a 2D table addressed by frame * size + index;
// bilinear interpolation written from primitives (int, frac and two
// weighted reads in each direction); os.lf_triangle; en.adsr; par over the
// two stereo channels.

declare name "Scanning Wavetable";
declare description "32-frame wavetable with a moving resonant peak, scanned by LFO and envelope with stereo offset";
declare category "synthesizers/wavetable";
declare tags "wavetable, scanning, frames, resonance, stereo, lfo, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 110, 20, 1000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

position = hslider("[0]Position", 0.2, 0, 1, 0.001) : si.smoo;
lfoDepth = hslider("[1]LFO Depth", 0.3, 0, 1, 0.01) : si.smoo;
lfoRate  = hslider("[2]LFO Rate [unit:Hz]", 0.2, 0.01, 10, 0.01);
envDepth = hslider("[3]Envelope Depth", 0.4, -1, 1, 0.01) : si.smoo;
stereo   = hslider("[4]Stereo Offset", 0.05, 0, 0.3, 0.001) : si.smoo;
release  = hslider("[5]Release [unit:s]", 0.5, 0.01, 6, 0.01);

S = 512;    // samples per frame
F = 32;     // frames
K = 32;     // harmonics
twoPi = 2 * ma.PI;

// frame f: 1/k spectrum plus a peak of width 1.5 harmonics centered on c
frames(i) = sum(k, K, a(k + 1) * sin(twoPi * (k + 1) * x)) * 0.25
with {
    f = int(i / S);
    x = float(i % S) / S;
    c = 2 + f * 28 / (F - 1);
    a(k) = 0.3 / k + exp(0 - ((k - c) ^ 2) / (2 * 1.5 * 1.5));
};

table(idx) = rdtable(F * S, frames(ba.time), idx);

// bilinear read: frame position in [0, F-1], phase in [0, 1)
readScan(scan, phase) = (1 - u) * row(f0) + u * row(f0 + 1)
with {
    f0 = min(int(scan), F - 2);
    u  = scan - f0;
    pos = phase * S;
    i0  = int(pos);
    v   = pos - i0;
    row(f) = (1 - v) * table(f * S + i0) + v * table(f * S + (i0 + 1) % S);
};

phase = (+(freq / ma.SR) : ma.frac) ~ _;

env  = en.adsr(0.005, 1.5, 0.2, release, gate);
scan(ch) = position + lfoDepth * 0.5 * os.lf_triangle(lfoRate) + envDepth * env
         + (ch * 2 - 1) * stereo
         : max(0) : min(1) : *(F - 1);

amp = en.adsr(0.01, 0.4, 0.8, release, gate) * gain * 0.25;

process = par(ch, 2, readScan(scan(ch), phase) * amp);
