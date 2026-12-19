// Wavetable morphing
// Four different single-cycle waves stored one after the other in one
// table, and a morph position that slides continuously through them: at 0
// the first wave, at 1 the second, at 1.5 an equal blend of the second and
// the third, and so on. The waves are an organ-like sine with octaves, a
// hollow odd-harmonic wave, a bright full-spectrum wave and a vocal wave
// with two formant peaks. The morph position is the sum of a knob, a slow
// LFO and an envelope, so that each note travels through the timbres.
//
// Signal flow: init: 4 frames of 1024 samples (additive spectra) -> rdtable
//              run: phasor -> two frames read at the same phase, each
//              interpolated in phase -> crossfade by the morph fraction
//              -> ADSR -> gain
// Techniques: one rdtable holding several frames (frame * size + index);
// per-frame harmonic amplitudes chosen with ba.selectn at init time and
// normalized to the same RMS level; it.interpolate_linear for the
// interpolation in phase and between frames; morph from knob + os.osc LFO +
// en.adsr.

declare name "Wavetable Morph";
declare description "Continuous morph through four single-cycle wavetables stored in one rdtable, driven by knob, LFO and envelope";
declare category "synthesizers/wavetable";
declare tags "wavetable, morphing, rdtable, frames, interpolation, lfo, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 2000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

morph    = hslider("[0]Morph", 0.5, 0, 3, 0.01) : si.smoo;
lfoDepth = hslider("[1]LFO Depth", 0.5, 0, 1.5, 0.01) : si.smoo;
lfoRate  = hslider("[2]LFO Rate [unit:Hz]", 0.3, 0.01, 8, 0.01);
envDepth = hslider("[3]Envelope Depth", 1.5, -3, 3, 0.01) : si.smoo;
envDecay = hslider("[4]Envelope Decay [unit:s]", 1, 0.05, 6, 0.01);
release  = hslider("[5]Release [unit:s]", 0.4, 0.01, 6, 0.01);

S = 1024;        // samples per frame
F = 4;           // frames
K = 24;          // harmonics per frame
twoPi = 2 * ma.PI;

// amplitude of harmonic k (1 .. K) in frame f (0 .. 3)
amp(f, k) = ba.selectn(F, f,
    ba.if((k == 1) | (k == 2) | (k == 4) | (k == 8), 1 / sqrt(k), 0),      // organ
    ba.if(k % 2 == 1, 1 / k, 0),                                            // hollow
    1 / k,                                                                  // bright
    exp(0 - ((k - 3) ^ 2) / 2) + 0.6 * exp(0 - ((k - 9) ^ 2) / 4) + 0.05 / k); // vocal

// one sample of the table: frame = i / S, position in the cycle = i % S
frames(i) = sum(k, K, amp(f, k + 1) * sin(twoPi * (k + 1) * x)) * 0.5 / rms
with {
    f = int(i / S);
    x = float(i % S) / S;
    rms = sqrt(sum(k, K, amp(f, k + 1) ^ 2) / 2);
};

table(idx) = rdtable(F * S, frames(ba.time), idx);

// one frame read at a phase, linearly interpolated between two samples
readFrame(f, phase) = it.interpolate_linear(pos - i0, table(f * S + i0), table(f * S + (i0 + 1) % S))
with { pos = phase * S; i0 = int(pos); };

phase = (+(freq / ma.SR) : ma.frac) ~ _;

env = en.adsr(0.005, envDecay, 0.3, release, gate);
position = morph + lfoDepth * os.osc(lfoRate) + envDepth * env : max(0) : min(F - 1.001);

wave = it.interpolate_linear(position - f0, readFrame(f0, phase), readFrame(f0 + 1, phase))
with { f0 = int(position); };

process = wave * en.adsr(0.01, 0.3, 0.8, release, gate) * gain * 0.3;
