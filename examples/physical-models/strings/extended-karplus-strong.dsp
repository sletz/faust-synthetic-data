// Extended Karplus-Strong string
// The plucked-string loop of Karplus and Strong, extended with the filters
// that Jaffe and Smith proposed to make it more like a real string:
//
// - pick direction: a one-pole low-pass on the excitation (an up-stroke is
//   brighter than a down-stroke);
// - pick position: a comb filter on the excitation, x(n) - x(n - beta*P),
//   which removes the harmonics that have a node where the string is plucked;
// - dynamic level: a low-pass whose cutoff follows the velocity, so soft
//   notes are darker; the system is linear, so filtering the excitation is
//   the same as filtering the output;
// - string stiffness: a chain of first-order allpass filters in the loop that
//   delays the low frequencies more than the high ones, which stretches the
//   upper partials sharp, as in a stiff piano or guitar string;
// - tuning: the phase delay of the stiffness allpasses at the fundamental is
//   computed exactly, the rest of the period is an integer delay plus a
//   fractional allpass, so the note stays in tune at any stiffness.
//
// The excitation is one period of a ramp mixed with noise: the ramp gives a
// steady harmonic spectrum, the noise makes each pluck slightly different.
//
// Signal flow: gate -> ramp + noise burst -> direction -> position comb -> dynamics
//              -> string loop (delay, damping FIR, stiffness, tuning) -> out
// Techniques: with blocks, de.fdelay for the pick comb, fi.pole and
// fi.lowpass on the excitation, seq to chain allpass sections, the phase
// delay of an allpass computed with atan2, T60-based loop gain.
// Reference: D. A. Jaffe and J. O. Smith, "Extensions of the Karplus-Strong
// Plucked-String Algorithm", Computer Music Journal 7(2), 1983.

declare name "Extended Karplus-Strong";
declare description "Jaffe-Smith extended Karplus-Strong string with pick position, direction, dynamics and stiffness";
declare category "physical-models/strings";
declare tags "karplus-strong, jaffe-smith, plucked string, waveguide, stiffness, allpass, pick position";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 30, 1200, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

pickPos   = hslider("[0]Pick position", 0.15, 0.02, 0.5, 0.01);
pickDir   = hslider("[1]Pick direction", 0.5, 0, 0.95, 0.01);
stiffness = hslider("[2]Stiffness", 0.3, 0, 1, 0.01);
decay     = hslider("[3]Decay [unit:s]", 5, 0.3, 20, 0.01);
damping   = hslider("[4]Damping", 0.4, 0, 1, 0.01);
noisiness = hslider("[5]Noise", 0.4, 0, 1, 0.01);

period = ma.SR / freq;          // loop length in samples
w0 = 2 * ma.PI * freq / ma.SR;  // fundamental in radians per sample

// ---------- excitation ----------
excitation = burst : fi.pole(pickDir) * (1 - pickDir)
           : pickComb : dynamics
with {
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
    // one period of a falling ramp (rich, 1/h harmonics, zero mean) mixed
    // with noise (the random part of a real pluck)
    ramp = 1 - 2 * age / period;
    burst = (ramp * (1 - noisiness) + no.noise * noisiness) * (age < period) * gain;
    pickComb = _ <: _, de.fdelay(4096, pickPos * period) : -;
    // soft notes go through a darker low-pass
    dynamics = _ <: *(gain), (fi.lowpass(1, freq * 2) * (1 - gain)) :> _;
};

// ---------- string loop ----------
// first-order allpass (c + z^-1) / (1 + c z^-1)
allpass1(c) = _ <: *(c), mem :> + ~ *(-c);
// its phase delay in samples at the frequency w (radians per sample)
phaseDelay(c, w) = (w - 2 * atan2(c * sin(w), 1 + c * cos(w))) / w;

nStiff = 6;
// negative coefficient: more delay in the bass; its size is capped so that
// the dispersion never takes more than half of the period (high notes)
sMax = (period / (2 * nStiff) - 1) / (period / (2 * nStiff) + 1);
cStiff = 0 - min(0.85 * stiffness, max(0, sMax));
stiffDelay = nStiff * phaseDelay(cStiff, w0);
dispersion = seq(i, nStiff, allpass1(cStiff));

// linear-phase damping FIR: one sample of delay, unity gain at DC
b1 = 1 - 0.45 * damping;
b0 = (1 - b1) / 2;
dampingFilter = _ <: *(b0), @(1) * b1, @(2) * b0 :> _;

// what is left of the period after ~ (1), the FIR (1) and the dispersion
rest  = period - 2 - stiffDelay;
whole = max(0, int(rest - 0.5));
frac  = rest - whole;                          // about 0.5 to 1.5 samples
tuning = allpass1((1 - frac) / (1 + frac));

loopGain = 0.001 ^ (1 / (freq * select2(gate > 0, 0.15, decay)));

string = + ~ (@(whole) : dampingFilter : dispersion : tuning : *(loopGain));

// the gain leaves room for chords: four loud notes stay below 1
process = excitation : string : *(0.19);
