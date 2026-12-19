// Stereo phaser
// A chain of first-order allpass filters shifts the phase of the signal by
// an amount that depends on frequency; added back to the dry signal, the
// shifted copy cancels it at the frequencies where the shift is 180 degrees,
// which carves notches into the spectrum (one notch per two stages). An LFO
// sweeps the corner frequency of all stages together, exponentially between
// a low and a high limit, so the notches glide like a vintage phase pedal.
// Feedback from the end of the chain back to its input sharpens them. The
// right channel's LFO is offset in phase, so the sweep moves across the
// stereo image.
//
// Signal flow: input -> (+ feedback) -> 6 allpass stages -> wet
//              output = dry/wet blend per channel (0.5: deepest notches)
// Techniques: written from the primitives: each allpass stage
// y = a x + x[n-1] - a y[n-1] with mem and ~, its coefficient
// a = (tan(pi f / SR) - 1) / (tan(pi f / SR) + 1) computed per sample, seq
// to chain the stages, par over the two channels, an exponential sweep.

declare name "Stereo Phaser";
declare description "Six-stage stereo phaser with hand-written allpass stages, exponential sweep and feedback";
declare category "effects/modulation";
declare tags "phaser, allpass, notch, lfo, stereo, feedback, primitives";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

NSTAGES = 6;

rate     = hslider("[0]Rate [unit:Hz]", 0.4, 0.02, 8, 0.01);
fMin     = hslider("[1]Low [unit:Hz] [scale:log]", 200, 50, 2000, 1) : si.smoo;
fMax     = hslider("[2]High [unit:Hz] [scale:log]", 3000, 500, 12000, 1) : si.smoo;
feedback = hslider("[3]Feedback", 0.5, -0.9, 0.9, 0.01) : si.smoo;
spread   = hslider("[4]Stereo Phase [unit:deg]", 90, 0, 180, 1) / 360 : si.smoo;
mix      = hslider("[5]Mix", 0.5, 0, 1, 0.01) : si.smoo;

// first-order allpass y(n) = a x(n) + x(n-1) - a y(n-1)
allpass1(a) = _ <: *(a), mem :> + ~ *(0 - a);

// coefficient that puts the 90-degree point of a stage at f Hz
coef(f) = (t - 1) / (t + 1)
with {
    t = tan(ma.PI * min(f, 0.45 * ma.SR) / ma.SR);
};

// LFO 0..1 (raised cosine) with a phase offset in turns
lfo(offset) = 0.5 - 0.5 * cos(2 * ma.PI * ma.frac(phase + offset))
with {
    phase = (+(rate / ma.SR) : ma.frac) ~ _;
};

// exponential sweep: equal musical intervals for equal LFO steps
sweepFreq(offset) = fMin * pow(fMax / fMin, lfo(offset));

// the feedback loop peaks at 1 / (1 - |fb|); this gain keeps a sine at a
// resonant peak below full scale when the mix is 0.5
makeup = (1 - abs(feedback)) / (1 - abs(feedback) / 2);

// one channel: the allpass chain inside a feedback loop
phaser(offset) = _ <: *(1 - mix), (wet : *(mix)) :> *(makeup)
with {
    a = coef(sweepFreq(offset));
    wet = (+ : seq(i, NSTAGES, allpass1(a))) ~ *(feedback);
};

process = phaser(0), phaser(spread);
