// Spring reverb
// A model of the spring tank found in guitar amplifiers. A spring is
// dispersive: high frequencies travel through it at a different speed than
// low ones, so a click comes out as a descending "chirp", repeated each time
// the wave bounces between the two ends. The model follows the idea of
// Valimaki, Parker and Abel ("Parametric spring reverberation effect",
// J. Audio Eng. Soc., 2010): a long cascade of identical allpass filters
// spreads the frequencies in time (the chirp), inside a feedback loop whose
// delay sets the time between bounces. Two springs of slightly different
// lengths are summed, as in a real two-spring tank.
//
// Signal flow: input -> highpass -> [ (+ feedback) -> transit delay
//              -> 60 dispersion allpasses -> low-pass -> * decay ] x 2 springs
//              -> sum -> output = dry + mix * springs
// Techniques: written from the primitives: a "stretched" first-order allpass
// H(z) = (a + z^-K) / (1 + a z^-K) with @ and ~, chained by seq; de.fdelay
// for the transit delay (smoothed, so the length can be changed while
// playing); fi.highpass and fi.lowpass from the library around it.

declare name "Spring Reverb";
declare description "Two-spring tank model with dispersive allpass chains producing the typical chirps";
declare category "effects/reverbs";
declare tags "reverb, spring, dispersion, allpass, chirp, guitar amp";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

decay   = hslider("[0]Decay", 0.85, 0, 0.96, 0.01) : si.smoo;
chirp   = hslider("[1]Chirp", 0.6, 0.1, 0.8, 0.01) : si.smoo;
tension = hslider("[2]Length [unit:ms]", 35, 15, 60, 0.1) : si.smoo;
tone    = hslider("[3]Tone [unit:Hz] [scale:log]", 4000, 1000, 8000, 1) : si.smoo;
mix     = hslider("[4]Mix", 0.35, 0, 1, 0.01) : si.smoo;

NSTAGES  = 60;     // allpasses per spring: more stages, longer chirps
STRETCH  = 2;      // K, the unit delay of each allpass is replaced by z^-K
MAXDELAY = 2 ^ 14; // samples: 60 ms plus 10 % at 192 kHz is 12672

// stretched allpass: y(n) = a x(n) + x(n - K) - a y(n - K)
dispersion(a) = (_ <: *(a), @(STRETCH) :> _) : + ~ (@(STRETCH - 1) : *(-a));

// one spring; `ratio` lengthens or shortens it a little
spring(ratio) = (+ : transit : seq(i, NSTAGES, dispersion(chirp))
                   : fi.lowpass(2, tone)) ~ *(decay)
with {
    transit = de.fdelay(MAXDELAY, tension * ratio * ma.SR / 1000);
};

// the tail gets louder as the decay grows (energy ~ 1 / (1 - decay^2)):
// the output gain makes up for it
level = 0.6 * sqrt(1 - decay * decay);

springs = fi.highpass(2, 120) <: spring(1.0), spring(1.13) :> *(level);

process = _ <: *(1 - mix), (springs : *(mix)) :> _;
