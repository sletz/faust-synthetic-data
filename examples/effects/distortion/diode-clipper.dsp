// Diode clipper (RC circuit solved by Newton's method)
// The classic clipping circuit of many distortion pedals: the input voltage
// drives a capacitor through a resistor, and two diodes in antiparallel across
// the capacitor shunt the current when the voltage passes about 0.6 V. Below
// that threshold the circuit is a plain RC lowpass; above it, the diodes clamp
// the voltage softly.
//
// The circuit equation is C dv/dt = (u - v)/R - 2 Is sinh(v/Vt). It is
// discretized with the backward Euler method, which gives, at each sample, the
// implicit equation (1 + a) v + b sinh(v/Vt) = v[n-1] + a u, with a = T/(RC)
// and b = 2 T Is / C. Its left side is increasing and odd, so it has one
// solution, found with four Newton iterations. The starting point is the
// smaller of the two solutions obtained by ignoring one term or the other: it
// is always close to the true root, so the iterations converge quickly.
//
// Signal flow: input -> drive (to volts) -> implicit RC + diode stage
//              -> normalize by the clamped voltage (about 0.45 V) -> level
// Techniques: written from primitives: the state v[n-1] comes back through
// the ~ operator, the Newton iterations are unrolled at compile time by a
// recursive function with pattern matching on the iteration count.

declare name "Diode Clipper";
declare description "RC antiparallel diode clipper solved per sample with Newton iterations";
declare category "effects/distortion";
declare tags "distortion, diode, clipper, circuit model, newton, implicit, virtual analog";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

drive  = hslider("[0]Drive [unit:dB]", 20, 0, 40, 0.1) : ba.db2linear : si.smoo;
cutoff = hslider("[1]Cutoff [unit:Hz] [scale:log]", 6000, 1000, 15000, 1) : si.smoo;
level  = hslider("[2]Level [unit:dB]", -3, -30, 6, 0.1) : ba.db2linear : si.smoo;

// Circuit constants (silicon signal diode)
Is = 2.52e-9;       // saturation current (A)
Vt = 0.02585;       // thermal voltage (V)
C  = 10e-9;         // capacitor (F); R follows from the cutoff, R = 1/(2 pi fc C)
T  = 1 / ma.SR;

a = T * 2 * ma.PI * cutoff;  // T/(RC)
b = 2 * T * Is / C;

// Left side of the implicit equation and its derivative
h(v)  = (1 + a) * v + b * ma.sinh(v / Vt);
dh(v) = (1 + a) + b / Vt * ma.cosh(v / Vt);

// n Newton iterations on h(v) = p, unrolled at compile time
newton(0, p, v) = v;
newton(n, p, v) = newton(n - 1, p, v - (h(v) - p) / dh(v));

// Starting point: min of the linear-only and diode-only solutions
guess(p) = ma.signum(p) * min(abs(p) / (1 + a), Vt * ma.asinh(abs(p) / b));

// One sample of the circuit: previous voltage and input in, new voltage out
step(vPrev, u) = newton(4, p, guess(p))
with {
    p = vPrev + a * u;
};

clipper = (step ~ _);

process = *(drive) : clipper : /(0.45) : *(level);
