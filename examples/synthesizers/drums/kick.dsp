// Kick drum
// An electronic bass drum: a sine oscillator whose pitch falls quickly from
// a high value to the tuned frequency, plus a short burst of high-passed
// noise for the beater click, both shaped by envelopes started on each press
// of the gate, then a soft saturator for weight and loudness.
//
// Signal flow: gate -> rising edge -> pitch envelope -> sine (phase reset)
//              + noise click -> amplitude envelope -> tanh drive -> output
// Techniques: ba.impulsify on the gate so that a held gate plays one hit,
// a phase-reset phasor written with ~ so that every hit starts at the same
// phase, exponential decays as max ~ *(pole), en.ar for the body,
// fi.highpass on the click, ma.tanh normalized by tanh(drive).

declare name "Kick";
declare description "Electronic kick drum: pitch-swept sine, noise click and saturation";
declare category "synthesizers/drums";
declare tags "drum, kick, bass drum, pitch sweep, percussion, 808";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate   = button("gate");
tune   = hslider("[0]Tune [unit:Hz] [scale:log]", 50, 30, 120, 0.1);
punch  = hslider("[1]Punch [unit:st]", 30, 0, 48, 0.1);   // sweep depth in semitones
sweep  = hslider("[2]Sweep [unit:ms]", 40, 5, 200, 1) / 1000;
decay  = hslider("[3]Decay [unit:ms]", 450, 50, 2000, 1) / 1000;
click  = hslider("[4]Click", 0.3, 0, 1, 0.01);
drive  = hslider("[5]Drive", 2, 1, 8, 0.01);
level  = hslider("[6]Level", 0.7, 0, 1, 0.01) : si.smoo;

// one-sample impulse on each press (a held gate does not retrigger)
trig = gate : ba.impulsify;

// exponential decay that jumps to 1 on the trigger; t60 in seconds
expDecay(t60) = trig : max ~ *(ba.tau2pole(t60 / 6.91));

// pitch: starts `punch` semitones above `tune` and falls to it
freq = tune * ba.semi2ratio(punch * expDecay(sweep));

// sine whose phase goes back to 0 on each hit, for a repeatable attack
body = sin(2 * ma.PI * phase) * en.ar(0.001, decay, trig)
with {
    phase = (freq / ma.SR) : (+ : ma.frac) ~ *(1 - trig);
};

beater = no.noise * expDecay(0.008) : fi.highpass(2, 2500) : *(click);

saturate(x) = ma.tanh(drive * x) / ma.tanh(drive);

process = (body + 0.5 * beater) : saturate : *(level);
