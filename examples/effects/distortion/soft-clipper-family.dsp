// Soft clipper family
// A stereo saturator that offers five classic static soft-clipping curves:
// hyperbolic tangent, arctangent, cubic, algebraic (x / sqrt(1 + x^2)) and
// a hard clip for comparison. Every curve has a slope of 1 at the origin and
// tends to +-1. The input is driven into the curve, then the output is divided
// by the square root of the drive, a compromise that keeps the loudness about
// constant from clean to heavily clipped. A dry/wet mix gives parallel saturation.
//
// Signal flow: input -> drive -> selected curve -> 1/sqrt(drive) compensation
//              -> dry/wet mix -> output level (each channel independently)
// Techniques: the curves are plain functions applied to the same signal and
// chosen at run time with ba.selectn; ma.tanh and atan come from the
// libraries and the primitives; si.smoo on the gains; par(i, 2, ...) builds
// the stereo version from the mono one.

declare name "Soft Clipper Family";
declare description "Stereo saturator with five selectable clipping curves and loudness compensation";
declare category "effects/distortion";
declare tags "distortion, saturation, soft clipping, waveshaper, tanh, arctan, cubic, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

curve = nentry("[0]Curve [style:menu{'tanh':0;'arctan':1;'cubic':2;'algebraic':3;'hard clip':4}]", 0, 0, 4, 1);
drive = hslider("[1]Drive [unit:dB]", 12, 0, 40, 0.1) : ba.db2linear : si.smoo;
mix   = hslider("[2]Mix", 1, 0, 1, 0.01) : si.smoo;
level = hslider("[3]Level [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

// Each curve has a slope of 1 at the origin and saturates near +-1.
tanhCurve(x)  = ma.tanh(x);
atanCurve(x)  = atan(x * ma.PI / 2) * 2 / ma.PI;    // scaled so that it tends to +-1
cubicCurve(x) = ba.if(abs(x) < 1, xc - xc * xc * xc / 3, ma.signum(x) * 2 / 3) * 1.5
with {
    xc = x / 1.5;                                   // knee at 1.5 so the slope stays 1
};
algebraic(x)  = x / sqrt(1 + x * x);
hardClip(x)   = max(-1, min(1, x));

shaper(x) = x <: tanhCurve, atanCurve, cubicCurve, algebraic, hardClip
          : ba.selectn(5, curve);

// Drive into the curve, then compensate: a full-scale signal stays near full scale.
saturator(x) = shaper(x * drive) / sqrt(drive);

channel(x) = (x * (1 - mix) + saturator(x) * mix) * level;

process = par(i, 2, channel);
