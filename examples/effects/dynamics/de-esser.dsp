// De-esser
// A compressor that only listens to sibilance: its detector hears the
// voice through a band-pass filter tuned to the "s" and "sh" sounds
// (4 to 9 kHz), so the gain goes down only when that band is too loud.
// In wideband mode the whole voice is turned down during the sibilant; in
// split mode only the part of the spectrum above the frequency is, which
// is more transparent. A "listen" switch plays the sidechain band to help
// tuning the frequency.
//
// Signal flow: input -> band-pass (sidechain) -> envelope in dB
//              -> reduction above threshold (ratio, limited by range)
//              -> wideband: input * gain
//                 split:    low part + high part * gain
//              -> output (or the sidechain band when listening)
// Techniques: fi.bandpass for the sidechain, an.amp_follower_ar as a fast
// envelope follower, the gain computer written as one expression, a split
// made complementary by subtraction (high = input - low-pass) so the bands
// always add up to the input, si.interpolate to crossfade the modes, an
// attached vbargraph showing the reduction.

declare name "De-Esser";
declare description "Sibilance compressor with band-pass sidechain, wideband or split-band reduction and sidechain listen";
declare category "effects/dynamics";
declare tags "de-esser, sibilance, vocal, sidechain, compressor, split-band, dynamics";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

ds(x) = hgroup("De-Esser", x);

freq      = ds(vslider("[0]Frequency [unit:Hz] [scale:log]", 6000, 2000, 12000, 1)) : si.smoo;
threshold = ds(vslider("[1]Threshold [unit:dB]", -30, -60, 0, 0.1));
ratio     = ds(vslider("[2]Ratio", 6, 1, 20, 0.1));
range     = ds(vslider("[3]Range [unit:dB]", 12, 0, 24, 0.1));
split     = ds(checkbox("[4]Split band")) : si.smoo;
listen    = ds(checkbox("[5]Listen sidechain")) : si.smoo;
meter     = ds(vbargraph("[6]Reduction [unit:dB]", -24, 0));

// the sibilance band: a little less than an octave on each side of freq
sidechain = fi.bandpass(2, freq / 1.6, min(freq * 1.6, 0.45 * ma.SR));

// reduction in dB (<= 0) from the level of the sidechain band
reductionDb = sidechain : an.amp_follower_ar(0.0005, 0.06)
            : max(1e-9) : ba.linear2db
            : (threshold - _) * (1 - 1 / ratio) : min(0) : max(-range)
            : meter;

deEss(x) = processed * (1 - listen) + (x : sidechain) * listen
with {
    g         = x : reductionDb : ba.db2linear;
    low       = x : fi.lowpass(2, freq * 0.7);
    high      = x - low;                     // complementary: low + high = x
    wideband  = x * g;
    splitBand = low + high * g;
    processed = wideband, splitBand : si.interpolate(split);
};

process = deEss;
