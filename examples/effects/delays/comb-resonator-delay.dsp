// Comb resonator delay
// A very short feedback delay tuned to a musical pitch: any input, noise or
// drums, rings at the note and its harmonics, as a string or a tube would.
// The delay is a feedback comb filter, y[n] = b0 x[n-1] + g y[n-D], with
// D = SR / f. With a positive gain the comb peaks at every harmonic of f;
// with a negative gain it peaks at the odd harmonics of f / 2 only, a
// hollow, clarinet-like sound one octave lower. The right channel is tuned
// an interval away from the left, and a slow LFO detunes both a little so
// that the ringing beats and moves. The input gain b0 = 1 - |g| keeps the
// peak gain of the comb at 1 whatever the feedback.
//
// Signal flow: L -> fb_fcomb(D(note)) ----------------> mix -> L
//              R -> fb_fcomb(D(note + interval)) -----> mix -> R
// Techniques: fi.fb_fcomb (feedback comb with a fractional, linearly
// interpolated delay; aN is minus the feedback gain), a delay length
// computed from a pitch with ba.midikey2hz and ma.SR, a pitch smoother that
// starts from the default note instead of 0, os.osc as a detune LFO.

declare name "Comb Resonator Delay";
declare description "Stereo feedback comb tuned to a note and an interval, with polarity and detune, built on fi.fb_fcomb";
declare category "effects/delays";
declare tags "delay, comb, resonator, feedback, tuned, pitch, karplus";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

note     = hslider("[0]Note [unit:midi]", 48, 24, 96, 0.01);
interval = hslider("[1]Right Interval [unit:semitones]", 7, -12, 12, 0.01);
feedback = hslider("[2]Feedback [tooltip:Negative values ring one octave down, odd harmonics]", 0.92, -0.99, 0.99, 0.001) : si.smoo;
detune   = hslider("[3]Detune [unit:cents]", 6, 0, 50, 0.1);
rate     = hslider("[4]Detune Rate [unit:Hz]", 0.3, 0.01, 4, 0.01);
mix      = hslider("[5]Mix", 0.6, 0, 1, 0.01) : si.smoo;

MAXD = 2 ^ 13; // samples: note 24 (32.7 Hz) at 192 kHz needs 5871

// si.smoo starts from 0: smooth the distance to the default note instead,
// so the comb does not sweep up from 8 Hz at start-up
glided(p) = 48 + (p - 48 : si.smoo);

// delay length for a pitch in MIDI notes, the detune LFO added in cents
combLength(p, phase) = ma.SR / ba.midikey2hz(p + drift) : max(1) : min(MAXD - 1)
with {
    drift = detune / 100 * os.oscp(rate, phase);
};

// aN is minus the feedback gain; b0 keeps the resonance peaks at unity
resonator(p, phase) = fi.fb_fcomb(MAXD, combLength(p, phase), 1 - abs(feedback), 0 - feedback);

process = wetDry(resonator(glided(note), 0)),
          wetDry(resonator(glided(note + interval), ma.PI / 2))
with {
    wetDry(fx) = _ <: _, fx : *(1 - mix), *(mix) :> _;
};
