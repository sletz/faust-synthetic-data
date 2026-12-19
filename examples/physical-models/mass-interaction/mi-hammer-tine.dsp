// Hammer and tine (mass-interaction collision)
// A hammer hits a tuned tine, as in an electric piano, modelled with the
// Faust mass-interaction library. Nothing here is an envelope or a filter:
// the sound comes from masses, springs, dampers and a contact.
//
// Elements (mi.lib, Verlet scheme of CORDIS-ANIMA):
// - the tine: mi.oscil, a mass on a spring to its rest position, tuned so
//   that it rings at the note with the wanted decay;
// - an overtone mass: a lighter, stiffer mi.oscil near 7 times the note,
//   weakly coupled to the tine by mi.springDamper and struck by the hammer
//   too; it gives the bright "bell" at the start that fades faster than the
//   fundamental (its level in the pickup is the Bell control);
// - the hammer: a heavier mi.oscil on a soft, very damped spring (the key
//   action brings it back), resting a small gap below the tine;
// - the contacts: mi.collision between the hammer and each of the two
//   masses, a stiff spring-damper that exists only while they overlap
//   (one-sided, nonlinear).
//
// A key press gives the hammer an upward push (a one-sample force, its
// velocity grows with the MIDI velocity). The hammer flies across the gap,
// stays in contact for a short time (longer for a soft felt, i.e. a lower
// contact stiffness), bounces back, and the tine rings. A harder blow gives
// a shorter contact and a brighter sound, as on the real instrument.
//
// Tuning: for a unit mass with spring k and damper z per sample, Verlet
// has poles of radius sqrt(1 - z) and cos(theta) = (2 - k - z) /
// (2 sqrt(1 - z)): k and z are solved from the note and the decay time.
//
// Signal flow: gate -> push on the hammer -> mi.collision <-> tine
//              <-> mi.springDamper <-> overtone; velocities (pickup) -> out
// Techniques: mi.oscil, mi.collision, mi.springDamper, a three-mass network
// wired by hand in a ~ recursion, coefficients solved from the scheme.

declare name "MI Hammer Tine";
declare description "Electric-piano-like tine struck by a hammer through an mi.collision contact";
declare category "physical-models/mass-interaction";
declare tags "mass-interaction, mi, collision, hammer, tine, electric piano, verlet, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 40, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

decay    = hslider("[0]Decay [unit:s]", 2.5, 0.2, 8, 0.01);
hardness = hslider("[1]Felt hardness", 0.4, 0, 1, 0.01);
bell     = hslider("[2]Bell", 0.5, 0, 1, 0.01);

// spring k and damper z per sample of a unit-mass oscillator at f, T60 t
springOf(f, t) = 2 - dampOf(t) - 2 * sqrt(1 - dampOf(t)) * cos(2 * ma.PI * f / ma.SR);
dampOf(t) = 1 - 0.001 ^ (2 / (t * ma.SR));

// tine (unit mass); it is damped quickly once the key is released
tDecay = select2(gate > 0, 0.2, decay);
zTine = dampOf(tDecay);
// the coupling spring to the (stiff, almost still) overtone mass also pulls
// the tine back: it is taken out of the tine's own spring
kTine = springOf(freq, tDecay) - kCouple;

// overtone: mass 0.2, about 7 times the note (below Nyquist), shorter decay
mOver = 0.2;
fOver = min(7.1 * freq, 0.3 * ma.SR);
kOver = mOver * springOf(fOver, tDecay / 6);
zOver = mOver * dampOf(tDecay / 6);
kCouple = 0.02 * bell * springOf(freq, decay);

// hammer: mass 0.5, soft spring (about 4 Hz), strongly damped
mHam = 0.5;
kHam = mHam * springOf(4, 0.05);
zHam = mHam * dampOf(0.05);
gap = 0.05;
// contact stiffness, from soft felt to hard; capped so that the tine and
// the hammer stay stable while they touch. A short contact (hard felt)
// excites the overtone mass much more than a long one.
kContact = min(0.5, kTine * (5 + 60 * hardness ^ 2));
zContact = 0.1 * kContact;

push = (gate > gate') * mHam * (0.0005 + 0.0025 * gain);

// one step: positions in (from ~), positions out
// inputs: hammer, tine, overtone positions and the push
network(xH, xT, xO, f) = hammer, tine, over
with {
    // collision: contact when the hammer rises above xT - gap
    contact = (xH, xT) : mi.collision(kContact, zContact, 0 - gap, 0, 0);
    fHam  = contact : _, !;
    fTin1 = contact : !, _;
    // the hammer is wide enough to touch the overtone mass too
    contact2 = (xH, xO) : mi.collision(mOver * kContact, mOver * zContact, 0 - gap, 0, 0);
    coupling = (xT, xO) : mi.springDamper(kCouple, 0, 0, 0);
    fTin2 = coupling : _, !;
    forceOver = (coupling : !, _) + (contact2 : !, _);
    hammer = fHam + (contact2 : _, !) + f : mi.oscil(mHam, kHam, zHam, 0, 0, 0);
    tine   = fTin1 + fTin2 : mi.oscil(1, kTine, zTine, 0, 0, 0);
    over   = forceOver : mi.oscil(mOver, kOver, zOver, 0, 0, 0);
};

// electromagnetic pickup: it senses the velocity of the tine (and of the
// overtone mass), so every register comes out at a similar level
velocity = _ <: _, mem : -;

process = push : (network ~ (_, _, _)) : !, velocity, velocity
        : (_, *(bell) :> fi.dcblocker) : *(150);
