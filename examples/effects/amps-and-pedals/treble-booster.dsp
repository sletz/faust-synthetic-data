// Germanium treble booster
// One of the simplest guitar pedals: a single germanium transistor stage
// placed before an already overdriven amplifier. Its input capacitor is very
// small, so together with the input impedance of the transistor it forms a
// high-pass filter: the treble is amplified a lot, the bass hardly at all,
// and the amp behind it distorts in a brighter, more cutting way. The
// transistor itself saturates softly and asymmetrically when pushed.
//
// Here the input capacitor is chosen with a Range switch (three corner
// frequencies, from upper mids to treble, or a full-range position), a part
// of the dry signal is kept so that the bass does not disappear completely,
// and a Bias control moves the operating point of the transistor: centered it
// sounds clean and loud, off-center it clips earlier on one side.
//
// Signal flow: input -> first-order high-pass (range) -> boost -> + bias
//   -> asymmetric rational saturation -> - static offset -> DC blocker
//   -> + some dry signal -> level
// Techniques: written from primitives: the bilinear first-order high-pass is
// computed from tan and its difference equation written with ~ and mem, the
// range uses ba.selectn on four constants, the saturation is a rational
// function (no exp), x / (1 + |x|) shaped differently on each side.

declare name "Treble Booster";
declare description "Germanium-style treble booster with range switch, bias and asymmetric soft saturation";
declare category "effects/amps-and-pedals";
declare tags "booster, treble, germanium, transistor, pedal, guitar, high-pass";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

range = nentry("[0]Range [style:menu{'mid (700 Hz)':0;'upper mid (1.5 kHz)':1;'treble (3 kHz)':2;'full':3}]", 2, 0, 3, 1);
boost = hslider("[1]Boost [unit:dB]", 18, 0, 30, 0.1) : ba.db2linear : si.smoo;
bias  = hslider("[2]Bias", 0, -0.6, 0.6, 0.01) : si.smoo;
low   = hslider("[3]Low end", 0.25, 0, 1, 0.01) : si.smoo;
level = hslider("[4]Level [unit:dB]", -6, -30, 6, 0.1) : ba.db2linear : si.smoo;

// Corner frequency of the input capacitor (the full position nearly removes it)
corner = 700, 1500, 3000, 20 : ba.selectn(4, range) : si.smoo;

// Bilinear first-order high-pass:
// y[n] = a (x[n] - x[n-1]) + b y[n-1], with w = tan(pi fc / SR)
highpass1(fc) = _ <: _, mem : - : *(a) : + ~ *(b)
with {
    w = tan(ma.PI * fc / ma.SR);
    a = 1 / (1 + w);
    b = (1 - w) / (1 + w);
};

// Transistor: soft on the positive side (limit 1), softer and longer on the
// negative side (limit -1.5). Slope 1 at 0.
transistor(x) = select2(x > 0, x / (1 + abs(x) / 1.5), x / (1 + abs(x)));

stage(x) = transistor(boost * x + bias) - transistor(bias);

// DC blocker: removes the offset that the asymmetric curve creates
dcBlock(x) = x - x' : + ~ *(pole)
with { pole = exp(-2 * ma.PI * 8 / ma.SR); };   // corner at 8 Hz

process(x) = (x : highpass1(corner) : stage : dcBlock) + low * x : *(level);
