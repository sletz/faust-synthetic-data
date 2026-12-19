// Transient shaper
// A level-independent dynamics processor that works on the shape of each
// note instead of on its level: "Attack" makes the start of every hit
// punchier or softer, "Sustain" lengthens or shortens the tail, whatever
// the loudness of the hit. No threshold is needed, because the program
// compares two envelopes of the same signal with each other.
//
// Signal flow: max(|L|, |R|) -> fast-attack envelope and slow-attack
//              envelope -> their difference in dB is high at onsets
//              -> * attack amount; slow-release envelope and fast-release
//              envelope -> their difference is high in tails -> * sustain
//              amount; sum (dB, clamped) -> gain -> * L, R -> output
// Techniques: four an.amp_follower_ar envelope followers that differ only
// by their attack or release time, differences taken in dB (ratios of
// envelopes) so that they do not depend on the level, ba.db2linear, the
// two channels share one gain (stereo-linked) so the image stays put.

declare name "Transient Shaper";
declare description "Stereo transient designer with attack and sustain controls based on differences of envelope followers";
declare category "effects/dynamics";
declare tags "transient, shaper, attack, sustain, envelope-follower, drums, punch, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

ts(x) = hgroup("Transient Shaper", x);

attackAmt  = ts(vslider("[0]Attack [unit:%]", 30, -100, 100, 1)) / 100;
sustainAmt = ts(vslider("[1]Sustain [unit:%]", 0, -100, 100, 1)) / 100;
output     = ts(vslider("[2]Output [unit:dB]", -6, -24, 6, 0.1)) : ba.db2linear : si.smoo;
meter      = ts(vbargraph("[3]Gain [unit:dB]", -15, 15));

maxChange = 15;   // dB, in either direction

env(att, rel) = an.amp_follower_ar(att, rel) : max(1e-6) : ba.linear2db;

// > 0 dB while a hit starts: the fast-attack envelope is ahead of the slow one
onsetDb  = _ <: env(0.0005, 0.1), env(0.02, 0.1) : - : max(0);
// > 0 dB while a hit decays: the slow-release envelope stays above the fast one
tailDb   = _ <: env(0.0005, 0.4), env(0.0005, 0.04) : - : max(0);

shapeGain(level) = level <: onsetDb * attackAmt, tailDb * sustainAmt :> _
                 : max(-maxChange) : min(maxChange)
                 : meter : ba.db2linear;

process(l, r) = l * g * output, r * g * output
with {
    g = shapeGain(max(abs(l), abs(r)));
};
