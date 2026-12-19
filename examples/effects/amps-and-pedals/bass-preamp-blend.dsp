// Bass preamp with clean blend
// Distortion on a bass guitar has a classic problem: clipping the whole
// signal thins out the low end, the foundation of the mix. This preamp
// splits the signal with a Linkwitz-Riley crossover. The low band always
// stays clean; only the band above the crossover goes through the drive
// circuit, and the Blend control crossfades that band between its clean and
// its driven version. Because the two bands of a Linkwitz-Riley crossover add
// back to a flat (allpass) response, Blend at 0 is a clean bass.
// The drive is a two-stage saturation (a cubic soft clip then a tanh), with a
// low-pass afterwards that removes the fizz, like a speaker would. A
// three-band EQ with a sweepable middle shapes the result.
//
// Signal flow: input -> LR4 crossover -> low band (clean)
//                                     -> high band -> clean/driven blend
//              -> sum -> bass shelf -> mid peak -> treble shelf -> level
// Techniques: fi.crossover2LR4 (outputs low, high), ef.cubicnl and ma.tanh
// for the drive, fi.lowpass for the fizz filter, fi.lowshelf, fi.peak_eq
// and fi.highshelf for the EQ, vgroup and hgroup for the panel.

declare name "Bass Preamp Blend";
declare description "Bass preamp keeping the low end clean below a crossover, with drive blend and 3-band EQ";
declare category "effects/amps-and-pedals";
declare tags "bass, preamp, drive, blend, crossover, linkwitz-riley, eq";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

drv(x) = hgroup("[0]Drive", x);
eq(x)  = hgroup("[1]EQ", x);

crossover = drv(hslider("[0]Crossover [unit:Hz] [scale:log]", 250, 80, 800, 1)) : si.smoo;
drive     = drv(hslider("[1]Drive", 0.6, 0, 1, 0.01)) : si.smoo;
blend     = drv(hslider("[2]Blend", 0.7, 0, 1, 0.01)) : si.smoo;
fizz      = drv(hslider("[3]Fizz cut [unit:Hz] [scale:log]", 3500, 1000, 10000, 1)) : si.smoo;
bass      = eq(hslider("[0]Bass [unit:dB]", 3, -15, 15, 0.1)) : si.smoo;
mid       = eq(hslider("[1]Mid [unit:dB]", 0, -15, 15, 0.1)) : si.smoo;
midFreq   = eq(hslider("[2]Mid freq [unit:Hz] [scale:log]", 700, 200, 3000, 1)) : si.smoo;
treble    = eq(hslider("[3]Treble [unit:dB]", 0, -15, 15, 0.1)) : si.smoo;
level     = hslider("[2]Level [unit:dB]", -6, -40, 6, 0.1) : ba.db2linear : si.smoo;

// Drive circuit: pre-gain, cubic soft clip, tanh, fizz filter.
// ef.cubicnl takes a drive in [0, 1] and an offset (here 0.1, for some even
// harmonics; the following high-pass removes its DC).
driven = *(1 + 4 * drive)
       : ef.cubicnl(drive, 0.1)
       : *(2) : ma.tanh : *(0.7)
       : fi.highpass(1, 30)
       : fi.lowpass(2, fizz);

highBand = _ <: _, driven : si.interpolate(blend);

split = fi.crossover2LR4(crossover) : _, highBand : +;

equalizer = fi.lowshelf(1, bass, 100)
          : fi.peak_eq(mid, midFreq, midFreq / 1.2)
          : fi.highshelf(1, treble, 2500);

process = split : equalizer : *(level);
