// Spectral gate
// A noise gate that works band by band: the input is split into half-octave
// bands, and each band is turned down by Range when its own level falls
// under the threshold. Quiet hiss between the notes, or in the bands where
// the music has no energy, is attenuated while the bands that carry the
// sound pass untouched: a simple filter-bank denoiser and a creative
// "spectral thinning" effect when the threshold is pushed high. Threshold
// Tilt lowers the threshold of the high bands, which hold less energy in
// most music.
//
// Signal flow: input -> half-octave filter bank (14 bands)
//              -> per band: level follower -> open/closed -> gain smoothing
//              -> band x gain -> sum
// Techniques: fi.mth_octave_filterbank5 (bands add back to an allpass copy
// of the input, band 0 the highest), an.amp_follower_ar for the band levels,
// ba.linear2db and a comparison for the gate decision, si.onePoleSwitching
// for separate opening and closing times, par over the bands and :> to sum.

declare name "Spectral Gate";
declare description "Filter-bank noise gate: each half-octave band is gated on its own level";
declare category "effects/spectral";
declare tags "spectral gate, denoise, filter bank, noise gate, half-octave, dynamics";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

nBands = 14;
bandsPerOctave = 2;
fTop = 12000; // highest crossover: the 14 bands cover dc to Nyquist

threshold = hslider("[0]Threshold [unit:dB]", -45, -90, 0, 0.1);
tiltDb    = hslider("[1]Threshold tilt [unit:dB/oct]", -1.5, -6, 0, 0.1);
range     = hslider("[2]Range [unit:dB]", -30, -80, 0, 0.1);
openMs    = hslider("[3]Open [unit:ms]", 3, 0.5, 50, 0.1) / 1000;
closeMs   = hslider("[4]Close [unit:ms]", 120, 10, 1000, 1) / 1000;

// octaves of band i above the band centred near 1 kHz
octavesAbove1k(i) = ma.log2(fTop * 2 ^ ((0.5 - i) / bandsPerOctave) / 1000);

bandThreshold(i) = threshold + tiltDb * octavesAbove1k(i);

// gain of band i, computed from the band itself
gateGain(i, band) = select2(open, ba.db2linear(range), 1)
                  : si.onePoleSwitching(openMs, closeMs)
with {
    level = band : an.amp_follower_ar(0.001, 0.02) : ba.linear2db;
    open  = level > bandThreshold(i);
};

gateBand(i) = _ <: _, gateGain(i) : *;

process = fi.mth_octave_filterbank5(bandsPerOctave, fTop, nBands)
        : par(i, nBands, gateBand(i))
        :> _;
