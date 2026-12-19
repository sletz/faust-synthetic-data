// FM bell
// A tubular bell made by frequency modulation, after the bell example of
// Chowning's 1973 paper: the modulator runs at 1.4 times the carrier, an
// irrational-sounding ratio that produces an inharmonic spectrum, and the
// modulation index decays together with the amplitude, so the strike is
// bright and clangorous and the tail becomes an almost pure hum. Two such
// pairs, a strike and a lower hum, are layered and slightly detuned between
// left and right for a wider sound.
//
// Signal flow: for each layer: modulator (ratio * freq) -> frequency
//              deviation (index * modulator frequency * envelope) -> carrier
//              -> exponential decay; layers summed and spread to stereo
// Techniques: sy.fm, the library's chain of frequency-modulated oscillators
// (its index is a deviation in Hz, so the index is multiplied by the
// modulator frequency); en.ar with long releases as percussive envelopes;
// par over the two stereo sides with a tiny detune.

declare name "FM Bell";
declare description "Chowning-style inharmonic FM bell with decaying index, two layers and a stereo detune";
declare category "synthesizers/fm-and-pm";
declare tags "fm, bell, inharmonic, chowning, percussive, stereo, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 440, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

ratio   = hslider("[0]Modulator Ratio", 1.4, 0.5, 5, 0.001);
index   = hslider("[1]Index", 8, 0, 20, 0.01);
decay   = hslider("[2]Decay [unit:s]", 4, 0.2, 15, 0.01);
humMix  = hslider("[3]Hum Level", 0.4, 0, 1, 0.01) : si.smoo;
spread  = hslider("[4]Stereo Detune [unit:cent]", 4, 0, 20, 0.1) : si.smoo;

// one FM pair: carrier f, modulator f*r, index decaying with the note
pair(f, r, i, t) = sy.fm((f, f * r), (i * f * r * en.ar(0.001, t * 0.6, gate)))
                 * en.ar(0.002, t, gate);

bell(detune) = pair(f, ratio, index, decay)                 // the strike
             + humMix * pair(f * 0.5, ratio, index * 0.2, decay * 1.5)   // the hum
with { f = freq * 2 ^ (detune / 1200); };

process = par(side, 2, bell((side * 2 - 1) * spread * 0.5) * gain * 0.18);
