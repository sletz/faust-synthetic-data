// Karplus-Strong plucked string
// The classic Karplus-Strong algorithm written from the primitives. A burst of
// white noise, one period long, is written into a delay line whose length is
// the period of the note; the delay output is low-pass filtered and fed back.
// Each trip around the loop removes a little of the high frequencies, so the
// noise turns into a pitched tone that decays like a plucked string, the
// upper partials dying first.
//
// Tuning: the loop delay must equal SR/freq samples, which is rarely a whole
// number. The integer part is an @ delay; the fractional part is a first-order
// allpass filter, whose phase delay at low frequencies is d samples when its
// coefficient is (1-d)/(1+d) (Jaffe & Smith 1983). The loop filter is a
// symmetric three-tap FIR, so its delay is exactly one sample whatever the
// brightness, and the pitch does not move when the tone changes.
//
// Signal flow: gate -> noise burst -> (+ <- loop gain <- allpass <- FIR <- delay)
// Techniques: ~ for the feedback, @ with a variable length, a sample counter
// built with ~ to time the burst, pattern-free one-liners for the filters,
// loop gain computed from a T60 decay time, faster damping on note off.
// Reference: K. Karplus and A. Strong, "Digital Synthesis of Plucked-String
// and Drum Timbres", Computer Music Journal 7(2), 1983.

declare name "Karplus-Strong";
declare description "Plucked string from a noise burst in a tuned, filtered feedback delay";
declare category "physical-models/strings";
declare tags "karplus-strong, plucked string, delay, allpass, feedback, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 40, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

decay      = hslider("[0]Decay [unit:s]", 4, 0.3, 20, 0.01);
brightness = hslider("[1]Brightness", 0.5, 0, 1, 0.01);
release    = hslider("[2]Release [unit:s]", 0.2, 0.02, 2, 0.01);

// total loop delay in samples, split into an integer delay and a fraction
period = ma.SR / freq;
whole  = int(period - 1.5);     // samples taken by @, the FIR and ~
frac   = period - 1 - whole;    // between 0.5 and 1.5: the allpass part

// first-order allpass: y = c*x + x' - c*y'
allpass(c) = _ <: *(c), mem :> + ~ *(-c);
tuning = allpass((1 - frac) / (1 + frac));

// symmetric FIR b0, b1, b0 with b1 + 2*b0 = 1: unity gain at DC, one sample
// of delay at every frequency; b1 = 1 would leave the highs untouched
b1 = 0.5 + 0.45 * brightness;
b0 = (1 - b1) / 2;
loopFilter = _ <: *(b0), @(1) * b1, @(2) * b0 :> _;

// loop gain from the time the fundamental takes to fall 60 dB
t60 = select2(gate > 0, release, decay);
loopGain = 0.001 ^ (1 / (freq * t60));  // no smoothing: it must be right at once

// excitation: one period of noise after each rising edge of the gate
trigger = gate > gate';
age = (+(1) : *(1 - trigger)) ~ _;           // samples since the last trigger
burst = no.noise * (age < period) * gain;

string = (+ ~ (@(max(0, whole - 1)) : loopFilter : tuning : *(loopGain)));

// the gain leaves room for chords: four loud notes stay below 1
process = burst : string : *(0.2);
