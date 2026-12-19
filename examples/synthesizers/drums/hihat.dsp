// Metallic hi-hat
// The classic analog hi-hat recipe: six square-wave oscillators at
// inharmonic frequencies are summed into a dense metallic tone, which a
// band-pass and a high-pass filter turn into a bright shimmer. A short
// envelope gives a closed hat, a long one an open hat. The "Color" control
// scales all six frequencies together.
//
// Signal flow: 6 square oscillators -> sum -> band-pass -> high-pass
//              -> * envelope (closed or open decay) -> output
// Techniques: square waves written from the primitives (a phasor compared to
// 0.5), par and sum over a list of frequencies read with ba.take, a held
// gate turned into one hit with ba.impulsify, an exponential decay as
// max ~ *(pole), fi.bandpass and fi.highpass, select2 for closed/open.

declare name "Metallic Hi-Hat";
declare description "Hi-hat from six inharmonic square oscillators, band-passed, closed or open";
declare category "synthesizers/drums";
declare tags "drum, hi-hat, cymbal, metallic, square, inharmonic, 808";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate   = button("gate");
open   = checkbox("[0]Open");
color  = hslider("[1]Color", 1, 0.5, 2, 0.01) : si.smoo;
closedDecay = hslider("[2]Closed Decay [unit:ms]", 60, 10, 200, 1) / 1000;
openDecay   = hslider("[3]Open Decay [unit:ms]", 450, 150, 1500, 1) / 1000;
tone   = hslider("[4]Tone [unit:Hz] [scale:log]", 8000, 3000, 14000, 1);
level  = hslider("[5]Level", 0.6, 0, 1, 0.01) : si.smoo;

// six inharmonic frequencies (Hz), in the spirit of the analog drum machines
freqs = (205.3, 304.4, 369.6, 522.7, 540.0, 800.0);

// naive square wave in [-1, 1]: the filters below remove most of the aliasing
square(f) = f / ma.SR : (+ : ma.frac) ~ _ : <(0.5) : *(2) : -(1);

metal = sum(i, 6, square(ba.take(i + 1, freqs) * color)) / 6;

trig = gate : ba.impulsify;
decay = select2(open, closedDecay, openDecay);
env = trig : max ~ *(ba.tau2pole(decay / 6.91));

process = metal
        : fi.bandpass(1, tone * 0.6, tone * 1.4)
        : fi.highpass(2, 6000)
        : *(env * 50 * level) : ma.tanh;
