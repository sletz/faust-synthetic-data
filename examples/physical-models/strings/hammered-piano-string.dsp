// Hammered piano strings
// A piano-like voice: a felt hammer strikes a unison of three slightly
// detuned strings. Each string is a waveguide loop (Lagrange fractional
// delay, one-pole loss filter, two dispersion allpasses for the stiffness of
// the steel). The detuning makes the three strings drift in and out of phase,
// which gives the two-stage decay and the slow beating of a real piano note:
// a fast first decay while the strings are in phase, a long aftersound once
// they are not.
//
// Hammer: the felt is softer when hit gently, so a soft note is a longer,
// darker pulse and a hard note a short, bright one. The pulse is a raised
// half-cosine whose length and low-pass cutoff follow the velocity. The
// strike position (about 1/8 of the string) is a comb filter on the pulse.
// The damper falls on the strings when the key is released.
//
// Signal flow: gate -> hammer pulse -> strike comb -> 3 string loops
//              (L, C, R) -> stereo out
// Techniques: de.fdelaylti (3rd-order Lagrange) for tuning, phase delays of
// the loss filter and of the allpasses computed at the note so that every
// register stays in tune, par over the unison, register-dependent decay.

declare name "Hammered Piano String";
declare description "Piano-like voice: velocity-dependent felt hammer on three detuned stiff strings";
declare category "physical-models/strings";
declare tags "piano, hammer, struck string, waveguide, unison, detune, stiffness, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:12]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 261.63, 27.5, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

detune    = hslider("[0]Unison detune [unit:cents]", 1.5, 0, 8, 0.01);
hardness  = hslider("[1]Hammer hardness", 0.5, 0, 1, 0.01);
sustain   = hslider("[2]Sustain", 1, 0.2, 3, 0.01);
stiffness = hslider("[3]Stiffness", 0.4, 0, 1, 0.01);

// ---------- hammer ----------
hammer = pulse : fi.lowpass(2, cutoff) : strikeComb
with {
    v = gain * (0.5 + hardness);                   // effective impact speed
    // contact time in samples, never longer than one period of the note
    // (treble hammers are smaller and lighter)
    width = min(ma.SR * (0.004 - 0.0028 * min(1, v)), ma.SR / freq);
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
    pulse = 0.5 * (1 - cos(2 * ma.PI * age / width)) * (age < width) * gain;
    cutoff = freq * 2 + 6000 * min(1, v) ^ 2;
    strikeComb = _ <: _, de.fdelay(4096, ma.SR / freq / 8) : -;
};

// ---------- one string ----------
allpass1(c) = _ <: *(c), mem :> + ~ *(-c);
apPhaseDelay(c, w) = (w - 2 * atan2(c * sin(w), 1 + c * cos(w))) / w;
onePoleDelay(p, w) = atan2(p * sin(w), 1 - p * cos(w)) / w;

string(f) = + ~ (de.fdelaylti(3, 4096, len) : loss : dispersion : *(g))
with {
    w = 2 * ma.PI * f / ma.SR;
    // loss filter: darker in the bass, brighter in the treble; its gain at
    // the fundamental is lossAtF, taken into account in the loop gain
    p = 0.35 * min(1, (300 / f) ^ 2);
    loss = *(1 - p) : + ~ *(p);
    lossAtF = (1 - p) / sqrt(1 - 2 * p * cos(w) + p * p);
    c = 0 - 0.5 * stiffness * min(1, f / 1000 + 0.2);
    dispersion = allpass1(c) : allpass1(c);
    len = ma.SR / f - 1 - onePoleDelay(p, w) - 2 * apPhaseDelay(c, w);
    // T60 from about 18 s in the bass to 1 s in the treble; the damper
    // stops the note in a fraction of a second
    t60 = select2(gate > 0, 0.12, sustain * 18 * (55 / f) ^ 0.6 : min(30));
    // loop gain for that T60 at the fundamental, never above 1 (the loss
    // filter has unity gain at DC, so the loop stays stable)
    g = min(0.99999, 0.001 ^ (1 / (f * t60)) / lossAtF);
};

cents(c) = 2 ^ (c / 1200);
unison = _ <: string(freq / cents(detune)), string(freq), string(freq * cents(detune));

// left and right strings to their side, the center one to both
spread(l, c, r) = l + 0.7 * c, r + 0.7 * c;

// the gain leaves room for chords: four loud notes stay below 1
process = hammer : unison : spread : *(0.13), *(0.13);
