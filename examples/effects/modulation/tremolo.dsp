// Tremolo with shape control
// Periodic changes of volume, as in the tremolo circuits of guitar amps.
// The LFO shape morphs continuously from a triangle through a sine to an
// almost square wave: soft shapes give the smooth throb of a tube amp, the
// square gives a choppy, helicopter-like on/off. A symmetry control skews
// the wave so that the sound rises fast and falls slowly, or the reverse.
// The gain never goes below 1 - depth, and depth 1 silences the troughs.
//
// Signal flow: phase ramp -> skew -> shape (triangle / sine / square)
//              -> gain = 1 - depth * (1 - lfo) / 2 -> * input
// Techniques: written from the primitives: a phase accumulator with ~ and
// ma.frac, a piecewise-linear skew of the phase with select2, a waveshaper
// ma.tanh(k * sin) / ma.tanh(k) that squares up the sine, and a crossfade to
// a triangle for the lower half of the shape range.

declare name "Shape Tremolo";
declare description "Amplitude tremolo whose LFO morphs from triangle to sine to square, with a symmetry control";
declare category "effects/modulation";
declare tags "tremolo, amplitude modulation, lfo, waveshape, guitar, primitives";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate     = hslider("[0]Rate [unit:Hz]", 5, 0.1, 20, 0.01);
depth    = hslider("[1]Depth", 0.7, 0, 1, 0.01) : si.smoo;
shape    = hslider("[2]Shape", 0.5, 0, 1, 0.01) : si.smoo;    // 0 tri, 0.5 sine, 1 square
symmetry = hslider("[3]Symmetry", 0.5, 0.1, 0.9, 0.01) : si.smoo;

// phase 0..1 at the LFO rate
phase = (+(rate / ma.SR) : ma.frac) ~ _;

// skewed phase: the first half of the cycle takes `symmetry` of the period
skew(p) = select2(p < symmetry, 0.5 + 0.5 * (p - symmetry) / (1 - symmetry),
                                0.5 * p / symmetry);

// the three shapes, all between -1 and 1, peak at phase 0.25
sine(p)     = sin(2 * ma.PI * p);
triangle(p) = 1 - 4 * abs(ma.frac(p + 0.25) - 0.5);
squarish(p, k) = ma.tanh(k * sine(p)) / ma.tanh(k);

// shape 0..0.5: triangle -> sine; 0.5..1: sine -> square (k from 0 to 30)
lfo = select2(shape < 0.5, squarish(sp, k), triangle(sp) * (1 - m) + sine(sp) * m)
with {
    sp = skew(phase);
    m  = shape * 2;                       // crossfade amount in the lower half
    k  = 0.01 + 30 * (max(0, shape - 0.5) * 2) ^ 3;
};

gain = 1 - depth * (1 - lfo) / 2;

process = *(gain);
