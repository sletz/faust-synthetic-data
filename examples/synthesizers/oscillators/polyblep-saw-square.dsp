// PolyBLEP sawtooth and square, written by hand
// A phase accumulator drives a sawtooth and a square wave, each available in
// a naive version (the raw jump of the waveform, which aliases badly at high
// pitches) and a PolyBLEP version. PolyBLEP (polynomial band-limited step,
// Valimaki and Huovilainen 2007) replaces the sample just before and just
// after each jump by a two-sample quadratic correction, which removes most of
// the aliased partials at almost no cost.
//
// Signal flow: phasor -> naive saw / square -> (- PolyBLEP residual at each
//              jump) -> shape selector -> level
// Techniques: phase accumulator with ~ and ma.frac, the PolyBLEP residual as a
// piecewise polynomial with ba.if, the square as a saw minus a saw shifted by
// half a period (two corrections, one per edge), select2 between naive and
// corrected versions to compare them.

declare name "PolyBLEP Saw and Square";
declare description "Hand-written phasor with naive and PolyBLEP anti-aliased sawtooth and square waves";
declare category "synthesizers/oscillators";
declare tags "oscillator, polyblep, anti-aliasing, sawtooth, square, phasor";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

freq  = hslider("[0]Frequency [unit:Hz] [scale:log]", 220, 20, 8000, 0.01) : si.smoo;
shape = nentry("[1]Shape [style:menu{'Sawtooth':0;'Square':1}]", 0, 0, 1, 1);
mode  = nentry("[2]Mode [style:menu{'Naive':0;'PolyBLEP':1}]", 1, 0, 1, 1);
level = hslider("[3]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

// phase increment per sample, and the phase itself in [0, 1)
dt = freq / ma.SR;
phase = (+(dt) : ma.frac) ~ _;

// PolyBLEP residual: nonzero only within one sample on each side of a jump
// located at phase 0 (it smooths a step going from -1 to +1)
blep(t) = ba.if(t < dt, 2 * a - a * a - 1,
          ba.if(t > 1 - dt, b * b + 2 * b + 1, 0))
with {
    a = t / dt;        // position after the jump, 0..1
    b = (t - 1) / dt;  // position before the jump, -1..0
};

// sawtooth: ramps up, then falls by 2 at phase 0
naiveSaw   = 2 * phase - 1;
blepSaw    = naiveSaw - blep(phase);

// square: rises at phase 0, falls at phase 0.5
naiveSquare = ba.if(phase < 0.5, 1, -1);
blepSquare  = naiveSquare + blep(phase) - blep(ma.frac(phase + 0.5));

saw    = select2(mode, naiveSaw, blepSaw);
square = select2(mode, naiveSquare, blepSquare);

process = select2(shape, saw, square) * level;
