// Four-band parametric equalizer
// A stereo channel-strip equalizer: a low shelf, two fully parametric
// peaking bands and a high shelf, plus a high-pass filter to clear rumble.
// Each band has its own gain and frequency, the peaking bands a Q, and
// both channels share the same settings.
//
// Signal flow: input -> high-pass -> low shelf -> low-mid peak
//              -> high-mid peak -> high shelf -> output gain -> output
// Techniques: fi.highpass (Butterworth), fi.low_shelf and fi.high_shelf
// (third-order Butterworth shelves), fi.peak_eq_cq (constant-Q peaking
// sections), hgroup/vgroup to lay out one column per band, si.smoo on
// every parameter, par() to run the same chain on two channels.

declare name "Four-Band Parametric EQ";
declare description "Stereo four-band parametric equalizer with shelves, two peaking bands and a high-pass filter";
declare category "effects/filters-and-eq";
declare tags "eq, equalizer, parametric, shelf, peaking, channel-strip, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

eq(x) = hgroup("Parametric EQ", x);

// high-pass
hpOn   = eq(vgroup("[0]High-pass", checkbox("[0]On")));
hpFreq = eq(vgroup("[0]High-pass", hslider("[1]Freq [unit:Hz] [scale:log]", 40, 20, 500, 1))) : si.smoo;

// low shelf
lsGain = eq(vgroup("[1]Low shelf", hslider("[0]Gain [unit:dB]", 3, -15, 15, 0.1))) : si.smoo;
lsFreq = eq(vgroup("[1]Low shelf", hslider("[1]Freq [unit:Hz] [scale:log]", 120, 30, 600, 1))) : si.smoo;

// two peaking bands with the same layout
peakBand(i, f0, lo, hi) = fi.peak_eq_cq(gain, freq, q)
with {
    band(x) = eq(vgroup("[%j]Peak %i", x)) with { j = i + 1; };
    gain = band(hslider("[0]Gain [unit:dB]", 0, -15, 15, 0.1)) : si.smoo;
    freq = band(hslider("[1]Freq [unit:Hz] [scale:log]", f0, lo, hi, 1)) : si.smoo;
    q    = band(hslider("[2]Q", 1, 0.3, 10, 0.01)) : si.smoo;
};

// high shelf
hsGain = eq(vgroup("[4]High shelf", hslider("[0]Gain [unit:dB]", 2, -15, 15, 0.1))) : si.smoo;
hsFreq = eq(vgroup("[4]High shelf", hslider("[1]Freq [unit:Hz] [scale:log]", 8000, 1500, 16000, 1))) : si.smoo;

output = eq(vgroup("[5]Output", hslider("[0]Gain [unit:dB]", -6, -24, 12, 0.1))) : ba.db2linear : si.smoo;

// the high-pass is switched by a crossfade so that turning it on does not click
highPass = _ <: _, fi.highpass(2, hpFreq) : si.interpolate(hpOn : si.smoo);

channel = highPass
        : fi.low_shelf(lsGain, lsFreq)
        : peakBand(1, 400, 80, 2000)
        : peakBand(2, 2500, 500, 12000)
        : fi.high_shelf(hsGain, hsFreq)
        : *(output);

process = par(c, 2, channel);
