// Just intonation drone
// A slowly breathing drone made of eight sine partials tuned in just
// intonation above a tonic: the octaves, the pure fifth (3/2), the pure
// major third (5/4), the harmonic seventh (7/4) and the ninth (9/8), as
// whole-number ratios of the tonic. Because the ratios are exact, the tones
// fuse into one chord without beating. Each partial's amplitude drifts on
// its own, at its own slow rate, so that the chord keeps changing color, and
// the partials are spread across the stereo field.
//
// Signal flow: tonic -> 8 sines at just ratios -> * slow random amplitude
//              (one per partial) -> alternate left/right pan -> stereo sum
// Techniques: ratios as a list of exact fractions read with ba.take;
// decorrelated random sources from no.noises(8, i) (one per partial),
// sampled at a slow per-partial rate with ba.latch on os.lf_imptrain and
// smoothed with fi.lowpass; par(i, 8, ...) :> to stereo. A generator: it
// plays as soon as it runs.

declare name "Just Intonation Drone";
declare description "Eight just-intonation sine partials with independent slow random amplitude drifts, in stereo";
declare category "synthesizers/additive-and-organ";
declare tags "drone, just intonation, additive, ratios, ambient, stereo, generator";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tonic   = hslider("[0]Tonic [unit:Hz] [scale:log]", 110, 30, 440, 0.01) : si.smoo;
motion  = hslider("[1]Motion", 0.7, 0, 1, 0.01) : si.smoo;
rate    = hslider("[2]Drift Rate [unit:Hz]", 0.15, 0.01, 2, 0.01);
width   = hslider("[3]Stereo Width", 0.7, 0, 1, 0.01) : si.smoo;
level   = hslider("[4]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

N = 8;
// 1, 3/2, 2, 5/2 (major third two octaves up as 5/4 * 2), 3, 7/2, 4, 9/2
ratios = (1, 3/2, 2, 5/2, 3, 7/2, 4, 9/2);
// lower partials louder
weights = (1, 0.8, 0.7, 0.5, 0.45, 0.35, 0.3, 0.25);

// slow random amplitude in [1 - motion, 1] for partial i
drift(i) = no.noises(N, i) : ba.latch(os.lf_imptrain(r)) : fi.lowpass(2, r)
         : *(0.5) : +(0.5) : max(0) : min(1) : *(motion) : +(1 - motion)
with { r = rate * (1 + 0.37 * i); };   // each partial at its own rate

partial(i) = os.osc(tonic * ba.take(i + 1, ratios)) * ba.take(i + 1, weights) * drift(i);

// even partials lean left, odd ones right
pan(i) = _ <: *(0.5 - p), *(0.5 + p)
with { p = width * 0.5 * (2 * (i % 2) - 1); };

process = par(i, N, partial(i) : pan(i)) :> par(c, 2, *(level * 0.6));
