// DJ crossfader
// Fades between two stereo sources, A (inputs 1-2) and B (inputs 3-4), with
// a choice of three fader curves: linear (the sum of the gains is constant,
// which dips in loudness at the centre for unrelated material), equal power
// (sin/cos gains whose squares sum to 1, no dip for unrelated material), and
// a sharp "cut" curve for scratching, where both sources are at full level
// over most of the travel and each disappears only in the last few percent.
// Four inputs (two stereo pairs), two outputs.
//
// Signal flow: A (L, R) x gainA(x), B (L, R) x gainB(x) -> sum -> out
// Techniques: three gain laws written as small functions, ba.selectn to
// choose the curve at run time, a 2 ms smoothing of the position
// (si.smooth with ba.tau2pole) fast enough for scratching, si.bus and
// :> to sum the two stereo pairs.

declare name "Crossfader";
declare description "Two stereo sources crossfaded with linear, equal-power or sharp cut curves";
declare category "utilities";
declare tags "crossfader, dj, equal power, fade, mixer, scratch";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

position = hslider("[0]Position [tooltip:0 is A only, 1 is B only]", 0.5, 0, 1, 0.001) : si.smooth(ba.tau2pole(0.002));
curve    = nentry("[1]Curve [style:menu{'Linear':0;'Equal power':1;'Cut':2}]", 1, 0, 2, 1);
cutWidth = hslider("[2]Cut width [unit:%]", 5, 1, 30, 0.1) / 100;

// each law returns the gains of A and B for a position x in [0, 1]
linear(x)     = 1 - x, x;
equalPower(x) = cos(x * ma.PI / 2), sin(x * ma.PI / 2);
cut(x)        = min(1, (1 - x) / cutWidth), min(1, x / cutWidth);

gains = (linear(position), equalPower(position), cut(position))
      : ro.interleave(2, 3)        // (A gains...), (B gains...)
      : ba.selectn(3, curve), ba.selectn(3, curve);

gainA = gains : _, !;
gainB = gains : !, _;

process = (*(gainA), *(gainA)), (*(gainB), *(gainB)) :> _, _;
