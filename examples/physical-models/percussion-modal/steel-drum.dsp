// Steel drum (steelpan) note
// Each note of a steelpan is a small dome hammered into the drum's surface,
// and a tuner shapes it so that its first modes are harmonic: the
// fundamental, the octave and the octave plus a fifth (3rd harmonic), with
// a weak 4th. The note is not perfectly isolated: every mode is a pair of
// close resonances (the dome is not exactly round, and it couples with its
// neighbours), so the partials beat slowly, which gives the pan its
// shimmering, singing decay. The rubber-tipped stick is a soft pulse; the
// octave partial is strong and lasts long.
//
// The modes are band-pass resonators (fi.resonbp, a virtual-analog filter)
// with a Q computed from the wanted decay time, Q = pi * f * T60 / ln(1000),
// and an input gain that makes each impulse response start at the gain of
// the table. Each partial is split into two resonators detuned by +/- half
// the beating rate.
//
// Signal flow: gate -> stick pulse -> 4 partials x 2 detuned resonators
//              -> sum -> soft saturation -> out
// Techniques: fi.resonbp with Q derived from T60, nested par over partials
// and detuned pairs, a detune in Hz rather than in ratio (constant beating
// rate), ma.tanh as a gentle limiter.

declare name "Steel Drum";
declare description "Steelpan note: harmonic modal partials split into beating pairs, soft stick";
declare category "physical-models/percussion-modal";
declare tags "steelpan, steel drum, modal synthesis, beating, resonator, caribbean, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 330, 100, 1500, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

decay    = hslider("[0]Decay [unit:s]", 1.5, 0.3, 5, 0.01);
beatRate = hslider("[1]Beating [unit:Hz]", 1.2, 0, 5, 0.01);
softness = hslider("[2]Stick softness", 0.5, 0, 1, 0.01);

//          fundamental  octave  twelfth  double octave
harmonics = (1,          2,      3,       4);
gains     = (1,          0.8,    0.35,    0.15);
lengths   = (1,          0.9,    0.5,     0.3);
nPartials = ba.count(harmonics);

// band-pass mode whose impulse response starts at amplitude g
mode(f, t60, g) = fi.resonbp(f, q, g * ma.SR / (2 * ma.PI * f))
with { q = ma.PI * f * t60 / log(1000); };

// partial k: two resonators, beatRate apart
partial(k) = _ <: par(j, 2, mode(f + (j - 0.5) * beatRate, t60, g / 2)) :> _
with {
    f = freq * ba.take(k + 1, harmonics);
    t60 = decay * ba.take(k + 1, lengths);
    g = ba.take(k + 1, gains) * (f < 0.45 * ma.SR);
};

// stick: a raised-cosine pulse of unit area, 0.3 to 1.2 periods long
stick = (1 - cos(2 * ma.PI * age / width)) * (age < width) * gain / width
with {
    width = ma.SR / freq * (0.3 + 0.9 * softness);
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
};

// the gain leaves room for chords: four loud notes stay below 1
process = stick <: par(k, nPartials, partial(k)) :> *(0.5) : ma.tanh : *(0.7);
