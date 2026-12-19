// Butterworth low-pass: cascade or single direct form
// A fifth-order Butterworth low-pass designed inside the program by the
// bilinear transform, run in either of two structures that have the same
// transfer function: a cascade of one first-order and two second-order
// sections, or one fifth-order direct-form filter whose coefficients are the
// product of the three sections' polynomials. Above about SR/50 the two
// sound the same. Lower down, the poles of the high-order direct form crowd
// near z = 1 and become so sensitive to rounding that, in single precision,
// the filter turns unstable below about SR/100 (450 Hz at 44.1 kHz): this is
// why filters are built as cascades of low-order sections. Here the direct
// form's cutoff is therefore held at SR/50 or above, while the cascade goes
// down to 20 Hz.
//
// Signal flow: cutoff -> prewarped K = tan(pi fc / SR) -> section coefficients
//   cascade:     input -> fi.tf1 (real pole) -> fi.tf22t (Q 0.618)
//                      -> fi.tf22t (Q 1.618) -> output
//   direct form: input -> fi.iir(b0..b5, a1..a5) -> output (cutoff >= SR/50)
// Techniques: bilinear transform with prewarping written out, the analog
// Butterworth poles of order 5 (one real pole, pairs with Q = 1 / (2 cos k pi/5)),
// fi.tf1 and fi.tf22t (transposed direct form II) for the sections,
// polynomial multiplication written out for fi.iir, select2 between the two.

declare name "Butterworth Direct Forms";
declare description "Fifth-order Butterworth low-pass designed in Faust, as a tf1/tf22t cascade or a single fi.iir direct form";
declare category "effects/filters-and-eq";
declare tags "butterworth, lowpass, bilinear transform, biquad, direct form, iir, filter design";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

cutoff    = hslider("[0]Cutoff [unit:Hz] [scale:log]", 1500, 20, 15000, 1) : si.smoo;
structure = nentry("[1]Structure [style:menu{'Cascade':0;'Direct form':1}]", 0, 0, 1, 1);
level     = hslider("[2]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

// prewarped analog frequency of a cutoff fc
prewarp(fc) = tan(ma.PI * min(fc, 0.45 * ma.SR) / ma.SR);

// first-order section 1 / (s + 1) after the bilinear transform:
// gain b0 (= b1) and pole coefficient a1
firstOrder(K) = K / (K + 1), (K - 1) / (K + 1);

// second-order section 1 / (s^2 + s/Q + 1) after the bilinear transform:
// gain b0 (the numerator is b0 (1, 2, 1)), a1, a2
secondOrder(Q, K) = K * K * n, 2 * (K * K - 1) * n, (1 - K / Q + K * K) * n
with {
    n = 1 / (1 + K / Q + K * K);
};

Q1 = 1 / (2 * cos(ma.PI / 5));        // 0.618
Q2 = 1 / (2 * cos(2 * ma.PI / 5));    // 1.618

// coefficients of the three sections, picked out of the tuples
coefs(K) = environment {
    g1 = firstOrder(K) : _, !;
    p  = firstOrder(K) : !, _;
    g2 = secondOrder(Q1, K) : _, !, !;
    c1 = secondOrder(Q1, K) : !, _, !;
    c2 = secondOrder(Q1, K) : !, !, _;
    g3 = secondOrder(Q2, K) : _, !, !;
    d1 = secondOrder(Q2, K) : !, _, !;
    d2 = secondOrder(Q2, K) : !, !, _;
};

// the three sections in series
cascade(K) = fi.tf1(c.g1, c.g1, c.p)
           : fi.tf22t(c.g2, 2 * c.g2, c.g2, c.c1, c.c2)
           : fi.tf22t(c.g3, 2 * c.g3, c.g3, c.d1, c.d2)
with {
    c = coefs(K);
};

// the same filter as one fifth-order transfer function:
// A(z) = (1 + p z^-1)(1 + c1 z^-1 + c2 z^-2)(1 + d1 z^-1 + d2 z^-2)
// B(z) = g1 g2 g3 (1 + z^-1)^5
directForm(K) = fi.iir((g, 5 * g, 10 * g, 10 * g, 5 * g, g), (a1, a2, a3, a4, a5))
with {
    c = coefs(K);
    g = c.g1 * c.g2 * c.g3;
    // the two biquads multiplied first
    q1 = c.c1 + c.d1;
    q2 = c.c2 + c.c1 * c.d1 + c.d2;
    q3 = c.c1 * c.d2 + c.c2 * c.d1;
    q4 = c.c2 * c.d2;
    // then the first-order factor
    a1 = q1 + c.p;
    a2 = q2 + c.p * q1;
    a3 = q3 + c.p * q2;
    a4 = q4 + c.p * q3;
    a5 = c.p * q4;
};

process = _ <: cascade(prewarp(cutoff)), directForm(prewarp(max(cutoff, ma.SR / 50)))
          : select2(structure) : *(level);
