// Feed-forward RMS compressor
// A complete compressor written from primitives, block by block as in the
// textbook design of Giannoulis, Massberg and Reiss ("Digital Dynamic Range
// Compressor Design - A Tutorial and Analysis", JAES 2012). The level of
// the input is measured as a running RMS value in dB, a gain computer turns
// the part above the threshold into gain reduction according to the ratio,
// with a soft knee, and the reduction is smoothed with separate attack and
// release times before it is applied with a makeup gain. A bargraph shows
// the gain reduction.
//
// Signal flow: input -> x^2 -> one-pole average -> dB (level detector)
//              -> gain computer (threshold, ratio, knee) -> attack/release
//              smoothing -> + makeup -> dB to linear -> * input -> output
// Techniques: every stage from primitives: the averaging and the ballistics
// are one-pole filters closed with ~, the attack/release choice is a
// select2 on the direction of the change, the soft knee is the quadratic
// interpolation of the paper, the gain reduction meter is a vbargraph
// inserted in the gain path.

declare name "RMS Compressor";
declare description "Feed-forward RMS compressor with soft knee, attack and release, makeup gain and gain-reduction meter";
declare category "effects/dynamics";
declare tags "compressor, dynamics, rms, soft-knee, gain-reduction, feed-forward, meter";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

comp(x) = hgroup("RMS Compressor", x);

threshold = comp(vslider("[0]Threshold [unit:dB]", -18, -60, 0, 0.1));
ratio     = comp(vslider("[1]Ratio", 4, 1, 20, 0.01));
knee      = comp(vslider("[2]Knee [unit:dB]", 6, 0, 24, 0.1));
attack    = comp(vslider("[3]Attack [unit:ms] [scale:log]", 10, 0.1, 200, 0.01)) / 1000;
release   = comp(vslider("[4]Release [unit:ms] [scale:log]", 150, 5, 2000, 0.1)) / 1000;
window    = comp(vslider("[5]RMS window [unit:ms]", 10, 1, 100, 0.1)) / 1000;
makeup    = comp(vslider("[6]Makeup [unit:dB]", 3, 0, 24, 0.1)) : si.smoo;
meter     = comp(vbargraph("[7]Gain reduction [unit:dB]", -30, 0));

// pole of a one-pole filter with time constant tau (seconds)
pole(tau) = exp(-1 / (max(tau, 1e-5) * ma.SR));

// one-pole low-pass with a fixed pole
onePole(p) = loop ~ _
with {
    loop(previous, x) = p * previous + (1 - p) * x;
};

// level detector: running mean of x^2, in dB (10 log10 of a power)
levelDb = _ <: * : onePole(pole(window)) : max(1e-12) : log10 : *(10);

// static curve: gain change in dB (<= 0) for an input level in dB
gainComputer(level) = select3(region, 0, kneeGain, lineGain)
with {
    over     = level - threshold;
    w        = max(knee, 1e-3);
    slope    = 1 / ratio - 1;                       // <= 0
    kneeGain = slope * (over + w / 2) ^ 2 / (2 * w); // quadratic inside the knee
    lineGain = slope * over;                        // straight line above it
    region   = (2 * over > -knee) + (2 * over > knee);  // 0 below, 1 knee, 2 above
};

// attack when the reduction deepens, release when it recovers
ballistics = loop ~ _
with {
    loop(previous, target) = p * previous + (1 - p) * target
    with {
        p = select2(target < previous, pole(release), pole(attack));
    };
};

gainDb = levelDb : gainComputer : ballistics : meter;

// the input feeds both the detector and the gain stage
process = _ <: _, (gainDb : +(makeup) : ba.db2linear) : *;
