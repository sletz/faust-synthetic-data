// Passive tube program equalizer
// An equalizer in the style of the classic passive "program" equalizers
// of the 1950s broadcast and mastering racks. Its controls are knobs from
// 0 to 10 rather than decibels, on fixed, switched frequencies. Its famous
// trick is in the low section: boost and cut work at the same nominal
// frequency but with differently shaped curves, so turning both up gives
// a deep, round low-end bump with a dip just above it that cleans up the
// low mids. The high section has a peaking boost with a bandwidth control
// and a separate high-frequency shelf cut.
//
// Signal flow: input -> low boost (resonant shelf) -> low cut (gentle
//              shelf) -> high boost (peak, bandwidth) -> high cut (shelf)
//              -> output gain -> output (the same chain on both channels)
// Techniques: menus whose entries are the frequencies themselves, knob
// positions mapped to dB, fi.svf.ls with a Q above 0.707 for the resonant
// boost shelf, fi.lowshelf(1, ...) and fi.highshelf(1, ...) for the broad
// first-order cuts, fi.peak_eq_cq with Q from the bandwidth knob, si.smoo on
// every parameter so that frequency switches glide instead of clicking.

declare name "Tube Program EQ";
declare description "Passive program-equalizer style EQ with simultaneous low boost and cut, high peak and high shelf cut";
declare category "effects/filters-and-eq";
declare tags "eq, equalizer, passive, tube, program-eq, vintage, mastering, shelf";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

low(x)  = hgroup("[0]Low frequency", x);
high(x) = hgroup("[1]High frequency", x);

lowFreq   = low(nentry("[0]CPS [unit:Hz] [style:menu{'20':20;'30':30;'60':60;'100':100}]", 60, 20, 100, 1)) : si.smoo;
lowBoost  = low(hslider("[1]Boost", 4, 0, 10, 0.1)) : si.smoo;
lowAtten  = low(hslider("[2]Atten", 3, 0, 10, 0.1)) : si.smoo;

highFreq  = high(nentry("[0]KCS [unit:Hz] [style:menu{'3k':3000;'4k':4000;'5k':5000;'8k':8000;'10k':10000;'12k':12000;'16k':16000}]", 8000, 3000, 16000, 1)) : si.smoo;
bandwidth = high(hslider("[1]Bandwidth [tooltip:0 sharp, 10 broad]", 5, 0, 10, 0.1)) : si.smoo;
highBoost = high(hslider("[2]Boost", 3, 0, 10, 0.1)) : si.smoo;
cutFreq   = high(nentry("[3]Atten sel [unit:Hz] [style:menu{'5k':5000;'10k':10000;'20k':20000}]", 10000, 5000, 20000, 1)) : si.smoo;
highAtten = high(hslider("[4]Atten", 0, 0, 10, 0.1)) : si.smoo;

output = hslider("[2]Output [unit:dB]", -6, -24, 6, 0.1) : ba.db2linear : si.smoo;

// knob 0..10 to decibels: the maximum of each section
knob(maxDb, k) = maxDb * k / 10;

// low section: a resonant boost shelf and a broad first-order cut at the
// same frequency; the cut corner sits higher, so the two overlap into a dip
lowSection = fi.svf.ls(lowFreq, 0.9, knob(13.5, lowBoost))
           : fi.lowshelf(1, -knob(10, lowAtten), lowFreq * 1.5);

// high section: a peak whose Q goes from 3 (sharp) to 0.5 (broad), then a
// first-order shelf cut, kept below Nyquist at low sample rates
highSection = fi.peak_eq_cq(knob(16, highBoost), min(highFreq, 0.45 * ma.SR), q)
            : fi.highshelf(1, -knob(16, highAtten), min(cutFreq, 0.45 * ma.SR))
with {
    q = 3 * (0.5 / 3) ^ (bandwidth / 10);   // geometric sweep from 3 to 0.5
};

channel = lowSection : highSection : *(output);

process = par(c, 2, channel);
