// Mass-spring-damper oscillator
// The smallest mass-interaction model: one mass on a spring, with a damper,
// pushed by a force. It is the building block of every mass-interaction
// network (CORDIS-ANIMA, the Faust mi library, MIMS), written here from the
// primitives so that the numerical scheme is visible.
//
// Scheme: explicit Verlet (central differences), the one used by
// CORDIS-ANIMA. With the position x[n], the spring stiffness K and the
// damping Z expressed per sample (forces divided by the mass, times dt^2):
//   x[n+1] = 2 x[n] - x[n-1] - K x[n] - Z (x[n] - x[n-1]) + F[n]
// Its characteristic equation, z^2 - (2 - K - Z) z + (1 - Z) = 0, has poles
// of radius r = sqrt(1 - Z) and angle theta with cos(theta) =
// (2 - K - Z) / (2 r). Solving it backwards gives K and Z from the wanted
// frequency and T60, so the oscillator is tuned exactly (no warping), and
// it is stable for every setting because the poles stay inside the unit
// circle (K stays below 4 - 2Z for any frequency below Nyquist).
//
// A "hardening" control makes the spring stiffer when it is stretched
// (Duffing oscillator, K * (1 + h x^2), capped to stay stable): loud notes
// start sharp and fall to their pitch as they decay.
//
// Signal flow: gate -> force impulse -> Verlet mass-spring-damper -> out
// Techniques: a second-order recursion with ~ and mem, coefficients solved
// from the characteristic equation, an amplitude-dependent stiffness.

declare name "Mass-Spring-Damper";
declare description "One-mass Verlet oscillator tuned exactly from frequency and T60, with optional hardening spring";
declare category "physical-models/mass-interaction";
declare tags "mass-interaction, mass-spring, verlet, oscillator, duffing, cordis-anima, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

decay     = hslider("[0]Decay [unit:s]", 1.5, 0.05, 10, 0.01);
hardening = hslider("[1]Hardening", 0, 0, 2, 0.01);
release   = hslider("[2]Release [unit:s]", 0.3, 0.02, 2, 0.01);

theta = 2 * ma.PI * freq / ma.SR;
t60 = select2(gate > 0, release, decay);
r = 0.001 ^ (1 / (t60 * ma.SR));    // pole radius: -60 dB after t60
Z = 1 - r * r;                       // damping per sample
K = 2 - Z - 2 * r * cos(theta);      // stiffness per sample

// Verlet step: x is the position x[n] (fed back by ~), f the force
step(x, f) = 2 * x - x' - Keff * x - Z * (x - x') + f
with {
    // hardening spring, capped well inside the stability limit 4 - 2Z
    Keff = min(K * (1 + hardening * x * x), 3);
};

// a one-sample force on each rising edge of the gate; scaling it by
// sin(theta) makes the swing about `gain` at every frequency
force = (gate > gate') * gain * sin(theta);

// the gain leaves room for chords: four loud notes stay below 1
process = force : (step ~ _) : *(0.22);
