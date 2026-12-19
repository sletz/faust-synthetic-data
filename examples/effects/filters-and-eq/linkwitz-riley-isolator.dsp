// Three-band Linkwitz-Riley isolator
// The band isolator of DJ mixers: the signal is split into low, mid and
// high bands by a 4th-order Linkwitz-Riley crossover, each band has a gain
// from full kill to +6 dB and a kill switch, and the bands are summed
// again. Because Linkwitz-Riley low and high outputs add up to an all-pass,
// the isolator is transparent (flat magnitude) when every gain is at 0 dB,
// and a band can be removed completely without touching the others.
//
// Signal flow: input -> LR4 split at f1 -> low | rest -> LR4 split at f2
//              -> mid | high; low -> all-pass at f2 (phase match)
//              -> band gains and kills -> sum -> output gain -> output
// Techniques: a 4th-order Linkwitz-Riley filter is two identical 2nd-order
// Butterworth filters in series (fi.lowpass(2) and fi.highpass(2) twice);
// the low band goes through the all-pass formed by the LR4 pair at f2 so
// that its phase matches the other two bands; si.smoo on gains and
// crossover frequencies; par() for stereo.

declare name "Linkwitz-Riley Isolator";
declare description "Stereo three-band DJ isolator on a 4th-order Linkwitz-Riley crossover with band kills";
declare category "effects/filters-and-eq";
declare tags "eq, crossover, linkwitz-riley, isolator, dj, kill, bands, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

f1 = hslider("[0]Low-mid crossover [unit:Hz] [scale:log]", 250, 60, 1000, 1) : si.smoo;
f2 = hslider("[1]Mid-high crossover [unit:Hz] [scale:log]", 2500, 1200, 10000, 1) : si.smoo;
// a little headroom: the phase shift of the crossover can raise the peaks
level = hslider("[3]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

// one strip per band: a gain in dB (the bottom of the range kills) and a kill switch
// (strip is a function that puts a control in the band's own group)
bandGain(strip) = g
with {
    db   = strip(vslider("[0]Gain [unit:dB]", 0, -40, 6, 0.1));
    kill = strip(checkbox("[1]Kill"));
    g    = ba.db2linear(db) * (db > -40) * (1 - kill) : si.smoo;
};

lowStrip(x)  = hgroup("[2]Bands", vgroup("[0]Low", x));
midStrip(x)  = hgroup("[2]Bands", vgroup("[1]Mid", x));
highStrip(x) = hgroup("[2]Bands", vgroup("[2]High", x));

// Linkwitz-Riley 4th order = Butterworth 2nd order squared
lr4lp(f) = fi.lowpass(2, f) : fi.lowpass(2, f);
lr4hp(f) = fi.highpass(2, f) : fi.highpass(2, f);
lr4ap(f) = _ <: lr4lp(f), lr4hp(f) :> _;   // their sum is a 2nd-order all-pass

isolator = _ <: lowBand, midBand, highBand :> _
with {
    lowBand  = lr4lp(f1) : lr4ap(f2) : *(bandGain(lowStrip));
    midBand  = lr4hp(f1) : lr4lp(f2) : *(bandGain(midStrip));
    highBand = lr4hp(f1) : lr4hp(f2) : *(bandGain(highStrip));
};

process = par(c, 2, isolator : *(level));
