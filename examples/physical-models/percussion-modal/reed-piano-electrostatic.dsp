// Reed electric piano with an electrostatic pickup
// A steel reed is clamped at one end and carries a drop of solder at the
// other: filing the solder tunes it. A felt hammer strikes it, and the reed
// swings next to a charged plate, with which it forms a capacitor.
//
// The reed is a bar clamped at one end with a mass at its tip. Its modes are
// the roots b of
//   1/cosh(b) + cos(b) + m b (cos(b) tanh(b) - sin(b)) = 0
// where m is the mass of the solder over the mass of the reed, and their
// frequencies go as b^2. Without solder the ratios are 1 : 6.27 : 17.5; the
// more solder, the further the upper modes move away from the first one.
// Between m = 0 and an infinite mass, a root stays between two known values,
// so a bisection finds it: twenty steps, unrolled at compile time and shared
// by everything that uses them.
//
// The pickup makes most of the sound. The capacitance goes as 1/(1 - y), y
// being the displacement over the gap: when the reed comes close to the plate
// it grows much faster than it falls on the other side. A soft note is almost
// a sine, a loud one has a sharp peak in each period, the bark of the
// instrument. The capacitor and its resistor make a high-pass filter.
//
// Signal flow: gate -> felt pulse -> 3 modes -> displacement
//              -> y / (1 - y) -> high-pass -> level
// Techniques: a transcendental equation solved by bisection with pattern
// matching on the step count, pm.modeFilter for the modes, a pulse made from
// the age of the note, a nonlinearity that is the law of a sensor.

declare name "Electrostatic Reed Piano";
declare description "Struck reed with a solder mass at its tip, its modes solved by bisection, heard by a capacitive pickup that barks";
declare category "physical-models/percussion-modal";
declare tags "electric piano, reed, modal, pickup, capacitance, bisection, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 40, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

solder   = hslider("[0]Solder [tooltip:mass of the solder over the mass of the reed]", 0.2, 0, 2, 0.01);
hardness = hslider("[1]Felt hardness", 0.4, 0, 1, 0.01);
decay    = hslider("[2]Decay [unit:s]", 3, 0.3, 10, 0.01);
closest  = hslider("[3]Pickup [tooltip:how close a loud note comes to the plate]", 0.7, 0.05, 0.9, 0.01) : si.smoo;

// --- the modes of the reed
modeEquation(b) = 1 / ma.cosh(b) + cos(b) + solder * b * (cos(b) * ma.tanh(b) - sin(b));

// the root between lo and hi; `rising` is the sign of the slope there
bisect(0, rising, lo, hi) = (lo + hi) / 2;
bisect(n, rising, lo, hi) = bisect(n - 1, rising, select2(above, lo, mid), select2(above, mid, hi))
with {
    mid = (lo + hi) / 2;
    above = rising * modeEquation(mid) < 0;      // the root is above the middle
};

// roots without solder (right) and with an infinite one (left)
root(0) = bisect(20, -1, 0.01, 1.8752);
root(1) = bisect(20,  1, 3.9266, 4.6942);
root(2) = bisect(20, -1, 7.0685, 7.8549);
ratio(k) = (root(k) / root(0)) ^ 2;

// --- the hammer: a raised cosine of area 1, shorter when the felt is hard
// and when the blow is strong
struck = gate > gate';
age    = (+(1) : *(1 - struck)) ~ _;                               // samples since the blow
width  = ma.SR * (0.0045 - 0.0025 * hardness) * (1.3 - 0.6 * gain) * (220 / freq) ^ 0.7;
hammer = (1 - cos(2 * ma.PI * age / width)) / width * (age < width) * started
with { started = max(struck) ~ _; };                               // nothing before the first note

// --- the reed. The gain of pm.modeFilter is referred to 44.1 kHz: a pulse of
// area 1 needs the factor SR / 44100 to give the same ring at any rate. The
// upper modes are less moved, and die sooner
t60(k) = select2(gate > 0, 0.12, decay * (220 / freq) ^ 0.4) / (1 + 2 * k);
mode(k) = pm.modeFilter(min(f, 0.45 * ma.SR), t60(k), 0.5 / ratio(k) * (f < 0.45 * ma.SR))
with { f = freq * ratio(k); };
reed = hammer <: par(k, 3, mode(k)) :> *(1.3 * gain * gain * ma.SR / 44100);

// --- the pickup: the reed never touches the plate; 1 megohm and 300 pF make
// the corner of the high-pass, near 500 Hz
y = reed * closest : min(0.95);
pickup = y / (1 - y) : fi.highpass(1, 500);

// the gain leaves room for chords: four loud notes stay below 1
process = pickup * 0.39;
