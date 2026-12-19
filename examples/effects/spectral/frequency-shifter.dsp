// Frequency shifter (single-sideband)
// Moves every frequency of the input up or down by the same number of Hz,
// unlike a pitch shifter, which multiplies them: harmonic sounds become
// inharmonic, metallic or detuned, and small shifts give a slow phasing
// swirl. With feedback, each pass is shifted again, which gives the endless
// rising or falling "barber-pole" sweeps of the Bode frequency shifter.
//
// Signal flow: input (+ feedback) -> Hilbert pair (two allpass chains whose
//              outputs are 90 degrees apart) -> I cos(phi) + Q sin(phi)
//              -> output, and -> feedback
// Techniques: the 90-degree phase-difference network published by Olli
// Niemitalo (two chains of four second-order allpass sections, coefficients
// from his design, valid from about 20 Hz to 20 kHz at 44.1 kHz), each
// section written as y = c (x + y'') - x'' with ~, seq to chain them,
// a quadrature oscillator from os.lf_sawpos, single-sideband mixing (the sign
// of the shift sets the sideband), a feedback loop closed with ~.

declare name "Frequency Shifter";
declare description "Single-sideband frequency shifter with an allpass Hilbert network and feedback";
declare category "effects/spectral";
declare tags "frequency shifter, hilbert, single sideband, allpass, bode, inharmonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

shift    = hslider("[0]Shift [unit:Hz]", 150, -1000, 1000, 0.1) : si.smoo;
feedback = hslider("[1]Feedback", 0, 0, 0.9, 0.01) : si.smoo;
mix      = hslider("[2]Mix", 1, 0, 1, 0.01) : si.smoo;

// second-order allpass section in z^-2: y[n] = c (x[n] + y[n-2]) - x[n-2]
// (the ~ delays y by one sample, mem by the second one)
allpass2(c, x) = c * x - x'' : + ~ (mem : *(c));

// the two chains (squared coefficients of the published design)
coefsI = (0.6923878, 0.9360654322959, 0.9882295226860, 0.9987488452737);
coefsQ = (0.4021921162426, 0.8561710882420, 0.9722909545651, 0.9952884791278);

chain(coefs) = seq(k, 4, allpass2(ba.take(k + 1, coefs) ^ 2));

// in-phase (I) and quadrature (Q) versions of the input; the I chain gets
// one extra sample of delay, as in the original design
hilbert = _ <: (chain(coefsI) : mem), chain(coefsQ);

// quadrature oscillator at the shift frequency (negative = downwards)
phase = os.lf_sawpos(shift) * 2 * ma.PI;

ssb(i, q) = i * cos(phase) + q * sin(phase); // + keeps the upper sideband

shifter = (+ : hilbert : ssb) ~ *(feedback);

process = _ <: *(1 - mix), (shifter : *(mix)) :> _;
