// Pole-mixing filter
// Twelve responses from one ladder. A ladder filter is a chain of four equal
// one-pole low-passes H = 1 / (1 + s/w) with a feedback around it. The signals
// between the stages are the powers of H: 1, H, H^2, H^3, H^4. Any response
// that is a polynomial in H is therefore a mix of five signals that are already
// there, and choosing a response is choosing five gains:
//   low-pass   H^n                      6, 12, 18, 24 dB per octave
//   high-pass  (1 - H)^n                since 1 - H is the one-pole high-pass
//   band-pass  2 H (1 - H), and its square: a gain of 1 at the cutoff
//   notch      1 - 2 H (1 - H)          the ends without the middle
//   all-pass   (1 - 2 H)^4              since 1 - 2H is a one-pole all-pass
// Expanding the powers gives the coefficients of the table: (1 - H)^4 =
// 1 - 4H + 6H^2 - 4H^3 + H^4. The analog synthesizers with many filter modes,
// the Oberheim Xpander among them, were built this way.
//
// The gains are smoothed, so a change of mode is a crossfade between two
// responses of the same filter, without a click.
//
// The feedback is taken from H^4 whatever the mode, and it is solved within the
// sample (trapezoidal stages, zero-delay loop): the resonance is at the cutoff
// in every mode, and starts to ring by itself at 4.
//
// Signal flow: input -> [minus k * stage 4] -> 4 one-poles in series
//              -> 5 taps * 5 gains -> sum
// Techniques: polynomials in H as a table of coefficients read with
// ba.selectn, four states in a ~ loop, a linear delay-free loop solved by hand.

declare name "Pole-Mixing Filter";
declare description "One four-pole ladder whose five taps are mixed into twelve low-pass, high-pass, band-pass, notch and all-pass responses";
declare category "effects/filters-and-eq";
declare tags "filter, pole mixing, ladder, multimode, high-pass, band-pass, notch, all-pass, resonance";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

mode   = nentry("[0]Mode [style:menu{'LP24':0;'LP18':1;'LP12':2;'LP6':3;'HP24':4;'HP18':5;'HP12':6;'HP6':7;'BP12':8;'BP24':9;'Notch':10;'Allpass':11}]", 0, 0, 11, 1);
cutoff = hslider("[1]Cutoff [unit:Hz][scale:log]", 1000, 20, 16000, 0.1) : si.smoo;
k      = hslider("[2]Resonance", 1, 0, 3.9, 0.01) : si.smoo;
level  = hslider("[3]Level [unit:dB]", 0, -30, 12, 0.1) : ba.db2linear : si.smoo;

// gains of 1, H, H^2, H^3, H^4 for each mode, one list per tap
//        LP24 18 12  6   HP24  18  12  6   BP12 24   N   AP
tap0 = (  0,  0, 0, 0,    1,   1,  1,  1,   0,  0,   1,  1);
tap1 = (  0,  0, 0, 1,   -4,  -3, -2, -1,   2,  0,  -2, -8);
tap2 = (  0,  0, 1, 0,    6,   3,  1,  0,  -2,  4,   2, 24);
tap3 = (  0,  1, 0, 0,   -4,  -1,  0,  0,   0, -8,   0, -32);
tap4 = (  1,  0, 0, 0,    1,   0,  0,  0,   0,  4,   0, 16);
gainOf(list) = list : ba.selectn(12, mode) : si.smoo;

// --- one sample of the ladder: four states in, the input, then four new
// states and the five taps out
g = tan(ma.PI * min(cutoff, 0.45 * ma.SR) / ma.SR);
G = g / (1 + g);                    // what a stage passes of its input
r = 1 / (1 + g);                    // and of its state

tick(s1, s2, s3, s4, x) = next(y1, s1), next(y2, s2), next(y3, s3), next(y4, s4), u, y1, y2, y3, y4
with {
    // y4 = G^4 u + S with u = x - k y4: solved for u
    S = r * (G * (G * (G * s1 + s2) + s3) + s4);
    u = (x - k * S) / (1 + k * G ^ 4);
    y1 = G * u  + r * s1;
    y2 = G * y1 + r * s2;
    y3 = G * y2 + r * s3;
    y4 = G * y3 + r * s4;
    next(y, s) = 2 * y - s;         // trapezoidal integrator
};
taps = tick ~ si.bus(4) : par(i, 4, !), si.bus(5);

mix = *(gainOf(tap0)), *(gainOf(tap1)), *(gainOf(tap2)), *(gainOf(tap3)), *(gainOf(tap4)) :> _;

process = par(ch, 2, taps : mix : *(level));
