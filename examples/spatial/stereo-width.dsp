// Stereo width (mid/side imager)
// Encodes the stereo pair into mid (what the two channels share) and side
// (what differs between them), scales the side signal to narrow or widen the
// image, folds the low end to mono, and decodes back to left/right. A
// correlation meter shows the result: +1 for mono, 0 for unrelated channels,
// -1 for channels in opposite phase.
//
//   M = (L + R) / 2      S = (L - R) / 2
//   L' = M + w * S'      R' = M - w * S'
//
// w = 0 collapses to mono, w = 1 leaves the signal unchanged, w = 2 doubles
// the side signal. S' is the side signal high-passed: below the "Mono bass"
// frequency the image is mono, as is usual for vinyl cutting and club
// systems. Widening raises the level of the side part, so an automatic
// compensation lowers the output as w grows past 1, and the output starts
// 1.5 dB down: folding the bass to mono can raise the peaks slightly.
//
// Signal flow: L, R -> M/S matrix -> (side: high-pass, * width) -> L/R matrix
//              -> output gain -> L', R'; correlation meter on the output
// Techniques: sum/difference matrices written with primitives, fi.highpass
// (Butterworth) on the side channel, one-pole averages (si.smooth with
// ba.tau2pole) for the correlation coefficient, attach + hbargraph.

declare name "Stereo Width";
declare description "Mid/side stereo imager with width, mono bass and a correlation meter";
declare category "spatial";
declare tags "stereo, width, mid side, imager, mono bass, correlation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

width    = hslider("[0]Width [unit:%]", 100, 0, 200, 1) / 100 : si.smoo;
monoBass = hslider("[1]Mono bass [unit:Hz] [scale:log]", 120, 20, 500, 1);
midGain  = hslider("[2]Mid level [unit:dB]", 0, -12, 6, 0.1) : ba.db2linear : si.smoo;
outGain  = hslider("[3]Output [unit:dB]", -1.5, -24, 6, 0.1) : ba.db2linear : si.smoo;

toMS(l, r) = (l + r) / 2, (l - r) / 2;
toLR(m, s) = m + s, m - s;

// keep roughly the same loudness when the side part is boosted
compensation = 1 / sqrt(1 + max(0, width - 1) * 0.5);

imager = toMS : *(midGain), (fi.highpass(2, monoBass) : *(width)) : toLR
       : par(i, 2, *(outGain * compensation));

// Pearson correlation of the two channels over about 300 ms
correlation(l, r) = avg(l * r) / sqrt(max(1e-12, avg(l * l) * avg(r * r)))
with {
    avg = si.smooth(ba.tau2pole(0.3));
};

meter = hbargraph("[4]Correlation", -1, 1);

process = imager <: _, _, (correlation : meter) : _, attach;
