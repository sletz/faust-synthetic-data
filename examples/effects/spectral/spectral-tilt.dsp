// Spectral tilt
// Tilts the whole spectrum around a pivot frequency by a constant number of
// dB per octave: positive values brighten (each octave above the pivot is
// louder, each octave below quieter), negative values darken. This is the
// "tilt" found in mastering EQs and in spectral shapers, done here with a
// filter bank: the signal is split into octave bands that add back to an
// allpass version of the input, each band gets the gain its centre frequency
// calls for, and the bands are summed. At 0 dB/octave the output has a flat
// magnitude response.
//
// Signal flow: input -> octave filter bank (10 bands) -> per-band gain
//              -> sum -> output trim
// Techniques: fi.mth_octave_filterbank5 (allpass-complementary Butterworth
// band splits, band 0 the highest), centre frequencies computed from the
// crossover formula, gains in dB from log2(centre / pivot), clamped to
// +/-24 dB, smoothed per band with si.smoo, par and :> to recombine.

declare name "Spectral Tilt";
declare description "Octave filter-bank tilt EQ: constant dB per octave around a pivot frequency";
declare category "effects/spectral";
declare tags "tilt, eq, filter bank, octave bands, spectral shaping, mastering";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

nBands  = 10;     // bands, the dc and top bands included
bandsPerOctave = 1;
fTop    = 16000;  // highest crossover, Hz: crossovers at 16k, 8k, ..., 62.5 Hz

tilt  = hslider("[0]Tilt [unit:dB/oct]", 1.5, -6, 6, 0.1);
pivot = hslider("[1]Pivot [unit:Hz] [scale:log]", 1000, 100, 8000, 1);
trim  = hslider("[2]Output [unit:dB]", -3, -24, 12, 0.1) : ba.db2linear : si.smoo;

// centre of band i: halfway (on a log scale) between its two crossovers
centre(i) = fTop * 2 ^ ((0.5 - i) / bandsPerOctave);

bandGain(i) = tilt * ma.log2(centre(i) / pivot)
            : max(-24) : min(24)
            : ba.db2linear : si.smoo;

process = fi.mth_octave_filterbank5(bandsPerOctave, fTop, nBands)
        : par(i, nBands, *(bandGain(i)))
        :> *(trim);
