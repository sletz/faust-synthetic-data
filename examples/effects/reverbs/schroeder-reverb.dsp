// Schroeder reverb
// The first digital reverberator, after M. R. Schroeder, "Natural sounding
// artificial reverberation" (J. Audio Eng. Soc., 1962): four feedback comb
// filters in parallel build a dense set of decaying echoes, and two allpass
// filters in series smear each echo into many, without colouring the
// spectrum. The comb delays are chosen near 30 to 45 ms and mutually prime so
// that their echoes do not line up. Each comb gain is set from the reverb
// time: a comb of delay d loses 60 dB in T60 seconds when g = 10^(-3 d / T60).
//
// Signal flow: input -> 4 parallel combs -> sum -> allpass 5 ms
//              -> allpass 1.7 ms -> output = dry + mix * reverb
// Techniques: written from the primitives: comb y = x + g y[n-d] as + ~ (@ : *),
// allpass as a recursion whose loop also outputs the delayed state, delay
// lengths in samples from ma.SR, par and sum over a list with ba.take.

declare name "Schroeder Reverb";
declare description "Classic Schroeder reverberator: four parallel feedback combs and two series allpasses, from primitives";
declare category "effects/reverbs";
declare tags "reverb, schroeder, comb filter, allpass, primitives, classic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

t60 = hslider("[0]Reverb Time [unit:s]", 1.8, 0.2, 6, 0.01) : si.smoo : max(0.2); // smoo starts at 0
mix = hslider("[1]Mix", 0.3, 0, 1, 0.01) : si.smoo;

// comb and allpass delays in milliseconds, as in Schroeder's design
combMs    = (29.7, 37.1, 41.1, 43.7);
allpassMs = (5.0, 1.7);
APGAIN    = 0.7;

samples(ms) = int(ms * ma.SR / 1000) : max(2); // at least 2: the loops use @(d - 1)

// feedback comb: y(n) = x(n) + g * y(n - d); the ~ adds one sample of delay
comb(d, g) = + ~ (@(d - 1) : *(g));

// allpass: v(n) = x(n) + g v(n - d), y(n) = v(n - d) - g v(n)
allpass(d, g) = (+ <: @(d - 1), *(-g)) ~ *(g) : mem, _ :> _;

// gain that makes a comb of `d` samples decay by 60 dB in t60 seconds
combGain(d) = 10 ^ (-3 * d / (t60 * ma.SR));

combBank = _ <: par(i, 4, comb(d(i), combGain(d(i)))) :> *(0.25)
with {
    d(i) = samples(ba.take(i + 1, combMs));
};

diffusers = seq(i, 2, allpass(samples(ba.take(i + 1, allpassMs)), APGAIN));

reverb = combBank : diffusers;

process = _ <: *(1 - mix), (reverb : *(mix)) :> _;
