// Downward expander
// The gentle cousin of the noise gate: below the threshold, instead of
// cutting the signal off, the expander turns it down by Ratio dB for every
// dB the input falls, so quiet noise and room tone sink further while the
// decays of notes fade naturally instead of being chopped. The Range sets
// the deepest attenuation. The level is read by a peak follower that jumps
// up at once and falls back exponentially; the gain it asks for is then
// smoothed with separate opening (attack) and closing (release) times.
//
// Signal flow: input -> |x| -> an.amp_follower (peak, instant rise)
//              -> dB -> gain computer (threshold, ratio, range)
//              -> si.lag_ud (attack up, release down) -> dB to linear
//              -> * input -> output
// Techniques: an.amp_follower as the level detector, max(ma.EPSILON, .)
// before the logarithm so that silence gives a finite level instead of
// -inf, the static curve of a downward expander written out, si.lag_ud on
// the gain in dB (rising gain = the expander opening = attack), an attached
// hbargraph showing the attenuation, stereo-linked by detecting the louder
// channel.

declare name "Downward Expander";
declare description "Stereo-linked downward expander with ratio, range, peak detector and separate open/close times";
declare category "effects/dynamics";
declare tags "expander, downward expansion, noise reduction, envelope follower, dynamics, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

threshold = hslider("[0]Threshold [unit:dB]", -40, -80, 0, 0.1);
ratio     = hslider("[1]Ratio [tooltip:dB of attenuation per dB below the threshold]", 2, 1, 8, 0.1);
range     = hslider("[2]Range [unit:dB]", -30, -80, 0, 0.1);
attack    = hslider("[3]Attack [unit:ms] [scale:log]", 2, 0.1, 50, 0.1) / 1000;
release   = hslider("[4]Release [unit:ms] [scale:log]", 150, 10, 2000, 1) / 1000;
detectRel = hslider("[5]Detector release [unit:ms] [scale:log]", 30, 1, 300, 0.1) / 1000;

meter = hbargraph("[6]Attenuation [unit:dB]", -80, 0);

// peak level in dB; ma.EPSILON keeps log10 away from 0
levelDb = abs : an.amp_follower(detectRel) : max(ma.EPSILON) : ba.linear2db;

// static curve: 0 dB above the threshold, (ratio - 1) dB of cut per dB
// below it, never deeper than the range
gainDb(l) = min(0, (l - threshold) * (ratio - 1)) : max(range);

// the gain rises (opens) with the attack time and falls with the release
smoothGain = si.lag_ud(attack, release);

expander(l, r) = l * g, r * g
with {
    g = max(abs(l), abs(r)) : levelDb : gainDb : smoothGain
      <: attach(_, meter) : ba.db2linear;
};

process = expander;
