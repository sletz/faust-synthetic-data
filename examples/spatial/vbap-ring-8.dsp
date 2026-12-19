// Pairwise amplitude panning (2-D VBAP) on a ring of 8 loudspeakers
// A mono source is placed on a circle of 8 equally spaced loudspeakers by
// feeding only the two speakers that frame its direction, as in Vector Base
// Amplitude Panning (Pulkki, 1997). For a pair of speakers 45 degrees apart
// and a source at an angle u inside the pair, the 2-D VBAP gains are
// proportional to sin(45 - u) and sin(u); they are then normalized so that
// the total power is 1 whatever the direction. A "Spread" control adds an
// equal share to every speaker before the normalization, which blurs the
// source from a point to the whole ring.
//
// For speaker k at azimuth 45k degrees and a source at azimuth s:
//   u_k = angle between s and speaker k (0..180 degrees)
//   g_k = max(0, sin(45 - u_k)) / sin(45) + spread
//   out_k = in * g_k / sqrt(sum of g_j^2)
//
// Signal flow: mono -> 8 gains (par) -> 8 speakers
// Techniques: the gains written with par and sum over the speaker index,
// the power normalization from the sum of squares, a source that can turn
// on its own (the azimuth wraps at 360 degrees, where the gains are
// continuous), si.smoo on the manual azimuth and the spread.

declare name "VBAP Ring 8";
declare description "Pairwise constant-power (2-D VBAP) panner for a ring of 8 loudspeakers with spread";
declare category "spatial";
declare tags "vbap, panning, multichannel, ring, surround, octophonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 8;                 // loudspeakers, speaker k at 360 * k / N degrees
step = 360 / N;        // angle between two neighbours

azimuth = hslider("[0]Azimuth [unit:deg]", 20, -180, 180, 1) : si.smoo;
rotRate = hslider("[1]Rotation speed [unit:Hz]", 0, -2, 2, 0.01);
spread  = hslider("[2]Spread", 0, 0, 1, 0.01) : si.smoo;
level   = hslider("[3]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

deg2rad = *(ma.PI / 180);

source = azimuth + 360 * os.lf_sawpos(rotRate);

// angle in degrees (0..180) between the source and speaker k
gap(k) = acos(cos(deg2rad(source - step * k))) * 180 / ma.PI;

// raw VBAP gain of speaker k, plus the spread
raw(k) = max(0, sin(deg2rad(step - gap(k)))) / sin(deg2rad(step)) + spread;

norm = sqrt(sum(k, N, raw(k) * raw(k)));

process = *(level) <: par(k, N, *(raw(k) / norm));
