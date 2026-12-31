// Rattling resonator (loose mass in a gap)
// A tuned resonator carries a small loose mass that can move freely inside
// a gap, like a bead in a gourd, a snare wire on a drum head, a buzzing
// fret or a loose part of a bridge. While the resonator swings wider than
// the gap, the loose mass knocks against it at every cycle: the sound
// buzzes. As the note decays below the gap, the knocks stop and the tone
// becomes clean, which is the typical life of a rattle.
//
// Two masses, written from the primitives with the position Verlet scheme
// (CORDIS-ANIMA): per sample and per unit of mass,
//   x[n+1] = 2 x[n] - x[n-1] + F[n] / m
// - the resonator: unit mass on a spring and damper to its rest point,
//   with K and Z solved from the note and the decay (see the
//   mass-spring-damper example), struck by a one-sample force;
// - the loose mass: mass mb, with a light damper to the ground;
// - the contact: when the distance d between them exceeds half the gap, a
//   stiff spring pushes them back, F = kc * (|d| - gap/2) * sign(d), plus a
//   damper while in contact. It is zero inside the gap: a nonlinearity with
//   a dead zone, the essence of every rattle and buzz.
// kc is chosen so that kc / mb stays at 1, well inside the stability limit
// of the scheme (about 4). The loose mass rides along with the resonator
// most of the time, which lowers its pitch as a heavier mass would: the
// resonator's spring is tuned for the loaded mass 1 + mb.
//
// Signal flow: gate -> force on the resonator; resonator <-> dead-zone
//              contact <-> loose mass (~ over both positions);
//              resonator velocity (+ some of the loose mass) -> out
// Techniques: two coupled Verlet recursions in one ~, a dead-zone contact
// force, velocity output (x - x'), coefficients solved from the scheme.

declare name "Rattle Resonator";
declare description "Tuned resonator with a loose mass in a gap: dead-zone contact gives a buzz that fades with the note";
declare category "physical-models/mass-interaction";
declare tags "mass-interaction, rattle, buzz, contact, dead zone, verlet, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:6]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 147, 40, 1500, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

decay = hslider("[0]Decay [unit:s]", 3, 0.2, 10, 0.01);
gap   = hslider("[1]Gap", 0.25, 0.02, 0.5, 0.01);
loose = hslider("[2]Loose mass", 0.01, 0.002, 0.05, 0.001);
level = hslider("[3]Rattle level", 0.3, 0, 1, 0.01);

theta = 2 * ma.PI * freq / ma.SR;
t60 = select2(gate > 0, 0.2, decay);
r = 0.001 ^ (1 / (t60 * ma.SR));
Z = 1 - r * r;
mb = loose;
// the loose mass is mostly carried along by the resonator and lowers its
// pitch (by about 900 cents per unit of mass): the spring is tuned for the
// loaded mass 1 + mb
K = (2 - Z - 2 * r * cos(theta)) * (1 + mb);
kc = mb;                         // contact stiffness: kc / mb = 1
zc = 0.05 * mb;                  // contact damping
zb = 0.0005 * mb;                // light ground damping of the loose mass

// one step: positions of the resonator (xr) and of the loose mass (xb) in,
// one sample old (through ~); external force f on the resonator
step(xr, xb, f) = xrNew, xbNew
with {
    d = xb - xr;
    over = max(0, abs(d) - gap / 2);              // dead zone
    vRel = (xb - xb') - (xr - xr');
    fContact = (kc * over + zc * vRel * (over > 0)) * ma.signum(d);
    // forces per unit time step squared
    xrNew = 2 * xr - xr' - K * xr - Z * (xr - xr') + fContact + f;
    xbNew = 2 * xb - xb' - zb / mb * (xb - xb') - fContact / mb;
};

// strike: a one-sample force, scaled so that the swing is about `gain`
force = (gate > gate') * gain * sin(theta);

velocity = _ <: _, mem : -;

// the gain leaves room for chords: four loud notes stay below 1
process = force : (step ~ (_, _)) : velocity, velocity
        : (_, *(level) :> fi.dcblocker) : /(sin(theta)) : *(0.4) : ma.tanh : *(0.38);
