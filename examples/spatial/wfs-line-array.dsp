// Wave field synthesis on a line of 8 loudspeakers
// A virtual point source is placed behind a straight array of 8
// loudspeakers. Each speaker plays the source signal delayed by the time
// sound would take to travel from the virtual source to that speaker, and
// weighted by its distance, so that the wavefronts of the speakers add up in
// front of the array into the curved wavefront of the virtual source
// (Berkhout, de Vries and Vogel, 1993). The weight is the far-field
// simplification of the 2.5-D driving function, cos(phi) / sqrt(r):
// phi is the angle between the speaker's axis and the direction of the
// source, r the distance between them. The sqrt(jk) pre-filter of the full
// driving function (+3 dB per octave) is left out, as is the tapering of the
// array ends.
//
// Speaker i sits at x_i = (i - 3.5) * spacing, y = 0; the source at (xs, -ys)
// is ys metres behind the line. With r_i = sqrt((xs - x_i)^2 + ys^2):
//   delay_i = (r_i - ys) / c       (the common part ys / c is removed)
//   gain_i  = (ys / r_i) / sqrt(r_i / 1 m)
//
// Signal flow: mono -> 8 parallel (fractional delay -> gain) -> 8 speakers
// Techniques: par over the speakers with the geometry computed per index,
// de.fdelay for sub-sample delays, si.smoo on the source position so that
// moving it glides (with a slight Doppler shift) instead of clicking.

declare name "WFS Line Array";
declare description "Wave field synthesis of a virtual point source behind a line of 8 loudspeakers";
declare category "spatial";
declare tags "wave field synthesis, wfs, loudspeaker array, delay, multichannel, point source";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 8;            // loudspeakers on the line
c = 343;          // speed of sound, m/s

xs      = hslider("[0]Source x [unit:m] [tooltip:left-right position along the array]", 0.5, -4, 4, 0.01) : si.smoo;
ys      = hslider("[1]Source depth [unit:m] [tooltip:distance behind the array]", 2, 0.3, 10, 0.01) : si.smoo;
spacing = hslider("[2]Speaker spacing [unit:cm]", 20, 10, 50, 1) / 100 : si.smoo;
level   = hslider("[3]Level [unit:dB]", -3, -60, 6, 0.1) : ba.db2linear : si.smoo;

// geometry of speaker i
xi(i) = (i - (N - 1) / 2) * spacing;
ri(i) = sqrt((xs - xi(i)) ^ 2 + ys * ys) : max(0.01);  // never 0, it divides

delaySamples(i) = (ri(i) - ys) / c * ma.SR;
gain(i) = (ys / ri(i)) / sqrt(ri(i));

maxDelay = 4096;   // samples: 9 m of extra path at 192 kHz

driver(i) = de.fdelay(maxDelay, delaySamples(i)) : *(gain(i));

process = *(level) <: par(i, N, driver(i));
