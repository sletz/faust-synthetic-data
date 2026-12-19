// Octave fuzz
// A high-gain fuzz with an octave-up stage in front, in the spirit of the
// rectifier fuzz pedals of the late sixties. A full-wave rectifier (the
// absolute value) folds the negative half-waves up, which doubles the
// fundamental frequency; the Octave control blends it with the direct signal.
// The result is then amplified hard into an anti-aliased hard clipper with an
// adjustable bias that makes the clipping asymmetric and "sputtery" as the
// bias grows. A tone control and a DC blocker finish the sound.
//
// Signal flow: input -> high-pass (tighten) -> blend(direct, rectified) ->
//              DC blocker -> gain -> + bias -> ADAA hard clip -> DC blocker
//              -> tone lowpass -> level
// Techniques: the octave is abs() followed by fi.dcblocker (the rectified
// signal has a large DC component), aa.hardclip (first-order antiderivative
// anti-aliasing) for the clipper, fi.highpass and fi.lowpass Butterworth
// filters, si.smoo on every gain.

declare name "Octave Fuzz";
declare description "Fuzz with a full-wave rectifier octave-up stage and an anti-aliased biased hard clipper";
declare category "effects/distortion";
declare tags "distortion, fuzz, octave, rectifier, hard clip, adaa, bias";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

fuzz   = hslider("[0]Fuzz [unit:dB]", 30, 0, 50, 0.1) : ba.db2linear : si.smoo;
octave = hslider("[1]Octave", 0.7, 0, 1, 0.01) : si.smoo;
bias   = hslider("[2]Bias", 0.1, 0, 0.9, 0.01) : si.smoo;
tone   = hslider("[3]Tone [unit:Hz] [scale:log]", 3000, 400, 10000, 1) : si.smoo;
level  = hslider("[4]Level [unit:dB]", -9, -40, 0, 0.1) : ba.db2linear : si.smoo;

// The rectified half doubles the frequency; the factor 2 matches its level
// to the direct signal once the DC is removed.
octaveUp(x) = x * (1 - octave) + rectified * octave
with {
    rectified = 2 * abs(x) : fi.dcblocker;
};

// Biased clipper: the bias shifts the operating point, the constant
// aa.hardclip(bias) is subtracted so that silence stays silent.
clipper(x) = aa.hardclip(fuzz * x + bias) - aa.hardclip(bias);

process = fi.highpass(1, 120)
        : octaveUp
        : clipper
        : fi.dcblocker
        : fi.lowpass(2, tone)
        : *(level);
