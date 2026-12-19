// Channel vocoder
// The classic analog vocoder: the modulator (a voice, input 1) and the
// carrier (a synth or noise, input 2) are split by two identical banks of
// band-pass filters. In each band an envelope follower measures how loud the
// modulator is and sets the level of the carrier in the same band, so the
// carrier takes on the spectral envelope of the voice. A high-pass part of
// the modulator can be added back to keep the consonants intelligible.
// Two inputs (modulator, carrier) and one output.
//
// Signal flow: modulator -> 16 band-pass -> envelope followers --+
//              carrier   -> 16 band-pass -----------------------> x -> sum
//              modulator -> high-pass (sibilance) ---------------------> +
// Techniques: par over the bands with log-spaced centre frequencies,
// fi.bandpass (4th-order Butterworth band-pass) for both banks,
// an.amp_follower_ar for the envelopes, fi.highpass for the sibilance path,
// a bandwidth control that widens or narrows every band around its centre.

declare name "Channel Vocoder";
declare description "16-band channel vocoder: modulator envelopes shape the carrier band by band";
declare category "effects/spectral";
declare tags "vocoder, filter bank, envelope follower, band-pass, voice, robot";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

nBands = 16;
fLow   = 120;   // centre of the lowest band, Hz
fHigh  = 7000;  // centre of the highest band, Hz

bandwidth = hslider("[0]Bandwidth", 1, 0.3, 2, 0.01);
attack    = hslider("[1]Attack [unit:ms]", 5, 1, 50, 0.1) / 1000;
release   = hslider("[2]Release [unit:ms]", 40, 5, 300, 1) / 1000;
sibilance = hslider("[3]Sibilance [unit:dB]", -18, -60, 0, 0.1) : ba.db2linear : si.smoo;
outGain   = hslider("[4]Output [unit:dB]", 12, -12, 24, 0.1) : ba.db2linear : si.smoo;

// centre of band i, evenly spaced on a log scale
centre(i) = fLow * (fHigh / fLow) ^ (i / (nBands - 1));

// half the band spacing as a ratio, stretched by the bandwidth control
halfStep = ((fHigh / fLow) ^ (1 / (nBands - 1))) ^ (0.5 * bandwidth);

band(i) = fi.bandpass(2, centre(i) / halfStep, centre(i) * halfStep);

// one channel: the modulator band's envelope scales the carrier band
channel(i, mod, car) = (mod : band(i) : an.amp_follower_ar(attack, release))
                     * (car : band(i));

vocoder(mod, car) = sum(i, nBands, channel(i, mod, car));

process(mod, car) = (vocoder(mod, car) * outGain
                   + (mod : fi.highpass(4, 6000)) * sibilance) * 0.5;
