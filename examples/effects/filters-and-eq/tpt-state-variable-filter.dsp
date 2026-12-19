// TPT state-variable filter
// A state-variable filter discretized with the topology-preserving transform
// (trapezoidal integrators, zero-delay feedback) described by Vadim
// Zavalishin in "The Art of VA Filter Design". One structure gives the
// low-pass, band-pass and high-pass outputs at once; notch, peak and
// all-pass are sums of them. The cutoff can be swept quickly, even by audio
// rate modulation, without the instability of the older Chamberlin form.
//
// Signal flow: input -> [hp = (x - (k+g)s1 - s2) / (1 + kg + g^2)
//              -> integrator 1 -> bp -> integrator 2 -> lp] -> mode -> output
// Techniques: the two integrator states fed back with ~ (_,_), the solved
// zero-delay loop written in a with block, g = tan(pi fc / SR) prewarping,
// k = 1/Q damping, ba.selectn to pick the response, si.smoo on the controls.

declare name "TPT State-Variable Filter";
declare description "Zero-delay-feedback state-variable filter with low-pass, band-pass, high-pass, notch, peak and all-pass outputs";
declare category "effects/filters-and-eq";
declare tags "filter, svf, state-variable, tpt, zero-delay-feedback, zavalishin, resonant";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

mode   = nentry("[0]Mode [style:menu{'Low-pass':0;'Band-pass':1;'High-pass':2;'Notch':3;'Peak':4;'All-pass':5}]", 0, 0, 5, 1);
cutoff = hslider("[1]Cutoff [unit:Hz] [scale:log]", 800, 20, 18000, 0.1) : si.smoo;
reso   = hslider("[2]Q", 2, 0.5, 25, 0.01) : si.smoo;
level  = hslider("[3]Output [unit:dB]", -6, -24, 6, 0.1) : ba.db2linear : si.smoo;

g = tan(ma.PI * min(cutoff, 0.49 * ma.SR) / ma.SR);   // prewarped integrator gain
k = 1 / reso;                                          // damping

// One sample of the filter. s1 and s2 are the states of the two trapezoidal
// integrators at the previous sample; it returns the new states first (they
// go back through ~) and then the three basic responses.
svfTick(s1, s2, x) = s1next, s2next, lp, bp, hp
with {
    hp     = (x - (k + g) * s1 - s2) / (1 + k * g + g * g);
    bp     = g * hp + s1;
    lp     = g * bp + s2;
    s1next = bp + g * hp;
    s2next = lp + g * bp;
};

// close the loop on the two states, keep lp, bp, hp
svf = svfTick ~ (_, _) : !, !, _, _, _;

// build the six responses from lp, bp, hp (and the input for all-pass)
responses(x) = x : svf : shapes
with {
    shapes(lp, bp, hp) = lp,
                         k * bp,           // band-pass normalized to 0 dB at fc
                         hp,
                         lp + hp,          // notch: x - k*bp
                         lp - hp,          // peak: resonance on both sides
                         lp - k * bp + hp; // all-pass: x - 2k*bp
};

process = responses : ba.selectn(6, mode) : *(level);
