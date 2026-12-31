// Modal church bell
// Modal synthesis: a struck object is a sum of resonant modes, each one a
// damped sine with its own frequency, amplitude and decay time. A tuned
// church bell has a famous set of partials (hum, prime, tierce, quint,
// nominal and upper partials) whose ratios are not harmonic; the minor
// third of the tierce gives the bell its plaintive colour. The note that
// the ear hears (the strike note) is close to the nominal, so the freq
// control sets the nominal and every other partial follows from the table.
//
// Each mode is a pm.modeFilter (a two-pole resonance set by frequency, T60
// and gain), all driven by the same short strike and summed. The low
// partials ring the longest, the upper ones die quickly, as on a real bell.
// A strike-position control trades the low partials for the high ones
// (struck near the lip, a bell sounds rounder; nearer the shoulder, more
// metallic).
//
// Signal flow: gate -> strike (raised-cosine force pulse) -> 9 mode filters
//              in parallel -> sum -> out
// Techniques: tables of ratios, gains and decays read with ba.take inside
// par, pm.modeFilter, the sum of a parallel bank with :>, decays scaled
// by one global control.

declare name "Modal Bell";
declare description "Church bell from nine inharmonic modes (hum, prime, tierce, quint, nominal...)";
declare category "physical-models/percussion-modal";
declare tags "bell, modal synthesis, partials, inharmonic, resonator, physmodels, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 440, 100, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

decay      = hslider("[0]Decay [unit:s]", 6, 0.5, 20, 0.01);
strikePos  = hslider("[1]Strike position", 0.5, 0, 1, 0.01);
brightness = hslider("[2]Strike hardness", 0.5, 0, 1, 0.01);

// partials of a tuned bell, relative to the nominal
//          hum    prime  tierce quint  nominal deciem undec. duodec. upper 8ve
ratios  = (0.25,  0.5,   0.594, 0.751, 1.0,    1.258, 1.335, 1.505,  2.08);
gains   = (0.35,  0.5,   0.6,   0.25,  1.0,    0.45,  0.3,   0.35,   0.2);
// decay time of each partial, as a fraction of the global decay
lengths = (1.0,   0.6,   0.45,  0.35,  0.4,    0.25,  0.2,   0.15,   0.1);
nModes = ba.count(ratios);

// low partials (index 0) favoured at strikePos 0, high ones at 1
positionWeight(i) = 1 - strikePos + strikePos * (i + 1) / nModes;

mode(i) = pm.modeFilter(f, t60, g)
with {
    f = freq * ba.take(i + 1, ratios);
    t60 = decay * ba.take(i + 1, lengths);
    // silence any partial that would fall above Nyquist
    g = ba.take(i + 1, gains) * positionWeight(i) * (f < 0.45 * ma.SR);
};

// strike: one raised-cosine force pulse per note; a harder clapper is a
// shorter contact, whose spectrum reaches higher partials (an impulse
// would excite every mode with the gain of the table)
strike = 0.5 * (1 - cos(2 * ma.PI * age / width)) * (age < width) * gain / width
with {
    // contact time from one period of the nominal (soft) to 0.15 of it
    width = ma.SR / freq * (1 - 0.85 * brightness);
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
};

bell = _ <: par(i, nModes, mode(i)) :> _;

// the gain leaves room for chords: four loud notes stay below 1
process = strike : bell : *(0.17);
