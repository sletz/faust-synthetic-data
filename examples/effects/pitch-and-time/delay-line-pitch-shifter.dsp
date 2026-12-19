// Delay-line pitch shifter
// The classic time-domain pitch shifter: a delay whose length ramps steadily
// reads the input faster or slower than it was written, which raises or lowers
// its pitch. When the ramp reaches the end of the window it must jump back, so
// two read taps run half a window apart and a Hann crossfade hides each jump:
// a tap is silent at the very moment it wraps. The program builds the shifter
// by hand and, for comparison, can switch to the library's ef.transpose,
// which implements the same two-tap idea with a linear crossfade.
//
// Signal flow: input -> two fractional delay taps (phase p and p + 1/2)
//              -> Hann weights sin^2, cos^2 -> sum -> dry/wet mix
// Techniques: a wrapping phasor built with ~ and ma.frac (negative steps
// wrap too), delay ramp rate 1 - 2^(semitones/12), de.fdelay for the taps,
// sin^2 + cos^2 = 1 for a constant-gain crossfade, select2 between the
// hand-made shifter and ef.transpose, si.smoo on the mix.

declare name "Delay-Line Pitch Shifter";
declare description "Two-tap crossfaded delay-line pitch shifter, written by hand and compared with ef.transpose";
declare category "effects/pitch-and-time";
declare tags "pitch shifter, transpose, delay line, crossfade, hann window, phasor";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

shift   = hslider("[0]Shift [unit:semitones]", 7, -12, 12, 0.01);
windowMs = hslider("[1]Window [unit:ms]", 60, 20, 200, 1);
useLib  = checkbox("[2]Use ef.transpose");
mix     = hslider("[3]Mix", 1, 0, 1, 0.01) : si.smoo;

maxDelay = 16384; // samples: 200 ms at 48 kHz plus margin, a power of 2

windowSamples = windowMs * 0.001 * ma.SR;

// Pitch ratio: reading at speed r means the delay changes by (1 - r)
// samples every sample. A positive shift shortens the delay (r > 1).
ratio = 2 ^ (shift / 12);

// Phase of the delay ramp, in [0, 1): it moves by (1 - r) / W per sample
// and wraps in both directions (ma.frac(x) = x - floor(x)).
phase = (+(step) : ma.frac) ~ _
with {
    step = (1 - ratio) / windowSamples;
};

// one read tap: its delay follows the phase, its gain is a Hann window
// that is zero when the phase wraps from 1 back to 0
tap(p) = de.fdelay(maxDelay, 1 + p * windowSamples) : *(sin(ma.PI * p) ^ 2);

// two taps half a window apart; sin^2(pi p) + sin^2(pi (p + 1/2)) = 1
handShifter = _ <: tap(phase), tap(ma.frac(phase + 0.5)) :> _;

// the library version: window and crossfade in samples, shift in semitones
libShifter = ef.transpose(int(windowSamples), int(windowSamples / 2), shift);

shifter = _ <: handShifter, libShifter : select2(useLib);

process = _ <: *(1 - mix), (shifter : *(mix)) :> _;
