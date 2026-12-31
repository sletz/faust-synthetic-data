// Plucked chain with the mass-interaction library
// A string made of 16 masses linked by spring-dampers, fixed at both ends,
// plucked by a plectrum through the nonlinear pluck interaction of the
// Faust mass-interaction library (mi.lib). The network is wired by hand
// with par and selectors, the way MIMS would generate it.
//
// Elements:
// - masses: mi.oscil with no spring, used as a mass with a damper to the
//   ground (the overall decay);
// - links: mi.springDamper between neighbours, the two ends tied to fixed
//   points (constant position 0); the link damper only acts on the relative
//   motion, so it damps the high modes first;
// - plectrum: a position that sweeps across the string when the key is
//   pressed, coupled to one mass by mi.nlPluck: a repulsive force that grows
//   with the overlap, then falls to zero past a tipping point, so the
//   string is dragged along and suddenly released.
//
// Scheme: mi.lib's masses use the explicit Verlet scheme of CORDIS-ANIMA. A
// chain of N masses with fixed ends and stiffness K per sample (unit mass)
// has its first mode at cos(theta) = 1 - 2 K sin^2(pi / (2 (N + 1))): K is
// solved from the note frequency, and capped at 0.9 so that the highest mode
// (which needs K * 4 sin^2(N pi / (2 (N + 1))) < 4) is always stable. The
// discrete chain is dispersive: its upper modes are flat, unlike a real
// string, which gives it a slightly bell-like, "beaded" tone.
//
// Signal flow: gate -> plectrum sweep -> mi.nlPluck <-> mass P
//              16 x (mi.oscil mass) <-> 17 x mi.springDamper (~ feedback)
//              -> positions of two masses -> stereo out
// Techniques: mi.oscil, mi.springDamper, mi.nlPluck, routing of link forces
// with par and ba.selector, a recursion over a bus with ~ si.bus(N).

declare name "MI Plucked Chain";
declare description "16-mass chain built with mi.lib (springDamper links, nlPluck plectrum), stereo listening points";
declare category "physical-models/mass-interaction";
declare tags "mass-interaction, mi, chain, pluck, string, verlet, cordis-anima, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:6]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 50, 1000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

decay      = hslider("[0]Decay [unit:s]", 3, 0.2, 10, 0.01);
brightness = hslider("[1]Brightness", 0.6, 0, 1, 0.01);
pluckForce = hslider("[2]Pluck strength", 0.5, 0.1, 1, 0.01);

N = 16;
P = 3;                 // plucked mass (0-based), near one end
L1 = 5;                // listening masses for the two channels
L2 = 11;

// ---------- parameters per sample (unit masses) ----------
theta = 2 * ma.PI * freq / ma.SR;
K = min(0.9, (1 - cos(theta)) / (2 * sin(ma.PI / (2 * (N + 1))) ^ 2));
// ground damping from the decay time (pole radius sqrt(1 - z)); faster on
// key release
t60 = select2(gate > 0, 0.15, decay);
zGround = 1 - 0.001 ^ (2 / (t60 * ma.SR));
// link damping: more damping of the relative motion for a darker tone
zLink = 0.02 * K * (1 - brightness);

// ---------- network ----------
// forces of the 17 links on the 16 masses: link i joins points i and i+1
// of (ground, x0..x15, ground) and outputs (force on i, force on i+1); the
// force on mass j is link j's second output plus link j+1's first
linkForces = (0, si.bus(N), 0)
           <: par(i, N + 1, (ba.selector(i, N + 2), ba.selector(i + 1, N + 2))
                            : mi.springDamper(K, zLink, 0, 0))
           : !, par(j, N, +), !;

// plectrum on mass P: nlPluck(stiffness, scale, damping, x1r, x2r)
pluck(xMass, xPlectrum) = (xMass, xPlectrum)
                        : mi.nlPluck(pluckK, 0.5, 0, 0, 0) : _, !
with { pluckK = K * (1 + 3 * pluckForce); };

// one step: N positions (fed back) and the plectrum in, N positions out
step = si.bus(N + 1)
     <: (si.bus(N), ! : linkForces),
        ((ba.selector(P, N + 1), ba.selector(N, N + 1)) : pluck)
     : addAt(P)
     : par(j, N, mi.oscil(1, 0, zGround, 0, 0, 0));

// adds the last input to force number p
addAt(p) = si.bus(N + 1) <: par(j, N, ba.selector(j, N + 1) + ba.selector(N, N + 1) * (j == p));

// plectrum: sweeps from -A to +A in 30 ms when the key goes down, jumps
// back (without touching the string) when it goes up
plectrum = amplitude * (2 * ramp - 1)
with {
    amplitude = 0.6 + 0.6 * gain;
    ramp = gate : si.smooth(ba.tau2pole(0.01)) * gate;
};

// the gain leaves room for chords: four loud notes stay below 1
process = plectrum : (step ~ si.bus(N))
        <: ba.selector(L1, N), ba.selector(L2, N)
        : par(c, 2, fi.dcblocker : *(0.5));
