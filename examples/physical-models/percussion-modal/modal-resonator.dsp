// Modal resonator (stereo effect)
// Turns any sound into the excitation of a resonant object: the input goes
// through a bank of eight resonant modes, as if it were played into a set of
// tuned bars, strings or a bell, and the ringing is mixed with the dry
// sound. Drums become pitched, speech becomes metallic, noise becomes a
// chord. The same idea drives "resonator" effects and the body of many
// modal instruments.
//
// Three tunings are available, each a table of eight frequency ratios above
// the root: the harmonic series (string-like), a major chord spread over
// three octaves (musical), and the inharmonic ratios of a free bar
// (metallic). The tuning is chosen at run time with ba.selectn. Each mode
// is an fi.resonbp band-pass with unity peak gain whose Q is computed from
// the decay time; higher modes decay faster as the brightness goes down.
// The two channels use slightly detuned banks, which widens the image.
//
// Signal flow: L/R input -> 8-mode bank (detuned per side) -> make-up gain
//              and tanh -> mix with dry -> L/R output
// Techniques: run-time selection among tables with ba.selectn, fi.resonbp
// with Q from T60, smoothed root frequency, a 2 -> 2 effect built with par,
// modes above Nyquist muted (their filter clamped to stay stable).

declare name "Modal Resonator";
declare description "Stereo bank of 8 tuned resonant modes (harmonic, chord or bar tuning) excited by the input";
declare category "physical-models/percussion-modal";
declare tags "resonator, modal, effect, filter bank, tuned, stereo, metallic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

root       = hslider("[0]Root [unit:Hz] [scale:log]", 110, 40, 880, 0.01) : si.smoo;
tuning     = nentry("[1]Tuning [style:menu{'Harmonic':0;'Major chord':1;'Free bar':2}]", 0, 0, 2, 1);
decay      = hslider("[2]Decay [unit:s]", 2, 0.1, 10, 0.01);
brightness = hslider("[3]Brightness", 0.5, 0, 1, 0.01);
detune     = hslider("[4]Stereo detune [unit:cents]", 6, 0, 30, 0.1);
mix        = hslider("[5]Mix", 0.5, 0, 1, 0.01) : si.smoo;

harmonic = (1, 2, 3, 4, 5, 6, 7, 8);
chord    = (1, 1.25, 1.5, 2, 2.5, 3, 4, 5);          // root, M3, P5 and octaves
freeBar  = (1, 2.756, 5.404, 8.933, 13.345, 18.638, 24.812, 31.870);
nModes = 8;

ratio(k) = ba.selectn(3, tuning, ba.take(k + 1, harmonic), ba.take(k + 1, chord),
                      ba.take(k + 1, freeBar));

// one mode with unity peak gain; Q = pi * f * T60 / ln(1000)
mode(k, cents) = fi.resonbp(min(f, 0.45 * ma.SR), q, 1 / q) * (f < 0.45 * ma.SR) / sqrt(k + 1)
with {
    f = root * ratio(k) * 2 ^ (cents / 1200);
    t60 = decay * (1 / ratio(k)) ^ (1 - brightness);
    q = max(0.5, ma.PI * f * t60 / log(1000));
};

bank(cents) = _ <: par(k, nModes, mode(k, cents)) :> _;

// a narrow band-pass only lets through a small part of a broadband input,
// and the narrower the band (the longer the decay) the smaller that part:
// the wet path gets a make-up gain that grows as sqrt(decay), and ma.tanh
// keeps loud transients in check
makeup = 6 * sqrt(decay) : si.smoo;
channel(cents) = _ <: _, (bank(cents) : *(makeup) : ma.tanh) : mixer
with { mixer(dry, wet) = dry * (1 - mix) + wet * mix; };

process = channel(0 - detune / 2), channel(detune / 2);
