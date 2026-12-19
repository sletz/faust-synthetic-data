// Sample-rate reducer
// Imitates a converter running at a low sample rate: the signal is sampled at
// the chosen rate and each value is held until the next sampling instant
// (a zero-order hold). The rate is continuous, not limited to integer ratios
// of the host rate, because the sampling clock is a phase accumulator that
// fires a trigger each time it wraps around. Clock jitter makes the instants
// wander randomly, for an unstable, cheap-hardware sound.
//
// Without filtering, every frequency above half the new rate folds back as
// inharmonic aliasing, the classic "decimator" sound. Optional filters give
// the cleaner sound of a real low-rate converter: an anti-aliasing low-pass
// before the hold and a reconstruction low-pass after it, both at 45% of the
// new rate.
//
// Signal flow: clock (phase accumulator + jitter) -> trigger
//   each channel: input -> [anti-alias LPF] -> sample and hold (trigger)
//   -> [reconstruction LPF] -> mix -> output
// Techniques: the clock is a ~ loop with ma.frac, the trigger compares the
// phase with its previous value, the hold is a select2 inside a ~ loop (the
// same trigger for both channels keeps the stereo image), fi.lowpass for the
// optional filters, switched with select2.

declare name "Sample-Rate Reducer";
declare description "Stereo zero-order-hold decimator with continuous rate, clock jitter and optional anti-alias filters";
declare category "effects/lo-fi";
declare tags "decimator, sample rate, sample and hold, aliasing, jitter, lo-fi, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate    = hslider("[0]Rate [unit:Hz] [scale:log]", 6000, 200, 44100, 1) : si.smoo;
jitter  = hslider("[1]Jitter [unit:%]", 0, 0, 50, 0.1) / 100;
filters = checkbox("[2]Filters");
mix     = hslider("[3]Mix", 1, 0, 1, 0.01) : si.smoo;
level   = hslider("[4]Level [unit:dB]", -3, -30, 0, 0.1) : ba.db2linear : si.smoo;

// Phase accumulator: advances by rate/SR each sample, jitter varies the step
clockPhase = (+(increment) : ma.frac) ~ _
with {
    increment = min(1, rate / ma.SR * (1 + jitter * no.noise));
};

// 1 on the samples where the phase wrapped around
trigger = clockPhase <: _, mem : <;

// Zero-order hold: take the input when trig is 1, keep the last value otherwise
hold(trig, x) = select2(trig, _, x) ~ _;

filterCut = min(0.45 * rate, 0.45 * ma.SR);
optionalFilter = _ <: _, fi.lowpass(4, filterCut) : select2(filters);

channel(trig, x) = x * (1 - mix) + wet * mix
with {
    wet = x : optionalFilter : hold(trig) : optionalFilter;
};

// both channels use the same trigger signal (computed once by the compiler)
process(left, right) = channel(trigger, left) * level, channel(trigger, right) * level;
