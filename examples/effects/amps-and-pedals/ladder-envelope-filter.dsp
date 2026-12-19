// Ladder envelope filter
// A guitar or bass pedal built around a Moog-style ladder low-pass whose
// cutoff is opened by the playing. In Follow mode the cutoff tracks the
// level of the strings, so a hard pick says "wow" and a soft one stays
// dark. In Trigger mode a note louder than the threshold opens the filter
// at the Rise rate and, once it has decayed below the threshold, lets it
// close at the Fall rate: every note gets the same "bwow", whatever its
// level. The cutoff moves in octaves above the base frequency, and a soft
// clipper before the filter adds grit.
//
// Signal flow: input -> an.amp_follower_ud (level) -> sensitivity
//   Follow:  level -> 0..1
//   Trigger: level > threshold -> si.lag_ud(rise, fall) -> 0..1
//   -> base * 2^(range * amount) -> cutoff (kept below SR/8)
//   input -> drive -> tanh -> ve.moog_vcf(resonance, cutoff) -> level -> output
// Techniques: an.amp_follower_ud (instant peak with attack smoothing) as the
// envelope follower, si.lag_ud turning a threshold gate into an
// attack/release ramp, an exponential map from control to Hz, ve.moog_vcf
// kept in its stable range, a gain that compensates the ladder's passband
// loss with resonance (measured: DC gain 1 / (1 + 4 res)).

declare name "Ladder Envelope Filter";
declare description "Envelope-controlled Moog ladder filter pedal with follow and trigger modes";
declare category "effects/amps-and-pedals";
declare tags "envelope filter, auto-wah, moog, ladder, envelope follower, pedal, funk";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

mode      = nentry("h:Ladder/v:[0]Envelope/[0]Mode [style:menu{'Follow':0;'Trigger':1}]", 0, 0, 1, 1);
sens      = vslider("h:Ladder/v:[0]Envelope/[1]Sensitivity [unit:dB]", 12, 0, 40, 0.1) : ba.db2linear;
threshold = vslider("h:Ladder/v:[0]Envelope/[2]Threshold [unit:dB] [tooltip:trigger mode]", -30, -60, 0, 0.1) : ba.db2linear;
rise      = vslider("h:Ladder/v:[0]Envelope/[3]Rise [unit:ms] [scale:log]", 40, 1, 500, 1) / 1000;
fall      = vslider("h:Ladder/v:[0]Envelope/[4]Fall [unit:ms] [scale:log]", 300, 20, 2000, 1) / 1000;

base      = vslider("h:Ladder/v:[1]Filter/[0]Base [unit:Hz] [scale:log]", 200, 50, 2000, 1) : si.smoo;
range     = vslider("h:Ladder/v:[1]Filter/[1]Range [unit:oct]", 4, 0, 6, 0.01) : si.smoo;
res       = vslider("h:Ladder/v:[1]Filter/[2]Resonance", 0.6, 0, 0.95, 0.01) : si.smoo;
drive     = vslider("h:Ladder/v:[1]Filter/[3]Drive [unit:dB]", 6, 0, 24, 0.1) : ba.db2linear : si.smoo;
level     = vslider("h:Ladder/v:[1]Filter/[4]Output [unit:dB]", -6, -24, 6, 0.1) : ba.db2linear : si.smoo;

// level of the input: instant peak, then a 5 ms attack and a 150 ms release
envelope = abs : an.amp_follower_ud(0.005, 0.15);

// Follow: the scaled level itself, limited to 1
follow(e) = min(1, e * sens);

// Trigger: a gate when the level passes the threshold, turned into a ramp
// that rises with the rise time and falls with the fall time
trigger(e) = float(e > threshold) : si.lag_ud(rise, fall);

amount(x) = select2(mode, follow(e), trigger(e))
with {
    e = envelope(x);
};

cutoff(x) = base * pow(2, range * amount(x)) : min(ma.SR / 8);

// the ladder's DC gain is 1 / (1 + 4 res): give the passband its level back
makeup = 1 + 4 * res;

filter(x) = x * drive : ma.tanh : ve.moog_vcf(res, cutoff(x)) : *(makeup * level);

process = filter;
