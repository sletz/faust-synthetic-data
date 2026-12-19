// Three-band compressor
// A mastering-style multiband compressor: the stereo signal is split into
// low, mid and high bands by a Linkwitz-Riley crossover, each band is
// compressed with its own threshold, ratio and times, and the bands are
// summed again. Bass notes can then be controlled without pumping the
// vocals, or harsh highs tamed without dulling the whole mix. Each band is
// stereo-linked (one gain for L and R) and has its own gain-reduction meter.
//
// Signal flow: L, R -> 3-way LR4 crossover each -> low L/R, mid L/R, high L/R
//              -> per band: gain from max(|L|, |R|) -> * L, * R
//              -> sum of the bands -> output gain -> L, R
// Techniques: fi.crossover3LR4 (bands that sum back to an all-pass), co.
// compression_gain_mono as the gain computer of each band, fed with the
// louder of the two channels, ro.interleave to group the bands as
// (lowL, lowR, midL, midR, highL, highR), par() over the bands with
// per-band controls built from the band index, :> to sum the bands into
// two channels, attached vbargraph meters.

declare name "Three-Band Compressor";
declare description "Stereo three-band compressor on a Linkwitz-Riley crossover with per-band threshold, ratio, times and meters";
declare category "effects/dynamics";
declare tags "multiband, compressor, dynamics, crossover, linkwitz-riley, mastering, stereo, meter";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

mb(x) = hgroup("Multiband", x);

xLow  = mb(vgroup("[0]Crossover", hslider("[0]Low-mid [unit:Hz] [scale:log]", 200, 50, 1000, 1))) : si.smoo;
xHigh = mb(vgroup("[0]Crossover", hslider("[1]Mid-high [unit:Hz] [scale:log]", 3000, 1000, 12000, 1))) : si.smoo;
output = mb(vgroup("[0]Crossover", hslider("[2]Output [unit:dB]", 0, -24, 12, 0.1))) : ba.db2linear : si.smoo;

// defaults per band, by pattern matching on the band index
thrDefault(0) = -24;  thrDefault(1) = -20;  thrDefault(2) = -26;
ratioDefault(0) = 3;  ratioDefault(1) = 2.5; ratioDefault(2) = 3;
attDefault(0) = 20;   attDefault(1) = 10;   attDefault(2) = 3;    // ms: the highs react fastest
relDefault(0) = 250;  relDefault(1) = 150;  relDefault(2) = 80;   // ms: the lows recover slowest

// a control of band b, in that band's column
col(b, x) = mb(vgroup("[%c]Band %n", x))
with {
    c = b + 1;
    n = b + 1;
};

// one stereo band: a shared gain computed from the louder channel
compressBand(b, l, r) = l * g, r * g
with {
    thr    = col(b, hslider("[0]Threshold [unit:dB]", thrDefault(b), -60, 0, 0.1));
    ratio  = col(b, hslider("[1]Ratio", ratioDefault(b), 1, 20, 0.01));
    att    = col(b, hslider("[2]Attack [unit:ms] [scale:log]", attDefault(b), 0.5, 200, 0.1)) / 1000;
    rel    = col(b, hslider("[3]Release [unit:ms] [scale:log]", relDefault(b), 10, 2000, 1)) / 1000;
    makeup = col(b, hslider("[4]Makeup [unit:dB]", 3, 0, 18, 0.1)) : si.smoo;
    meter  = col(b, vbargraph("[5]Gain reduction [unit:dB]", -24, 0));

    reduction = max(abs(l), abs(r)) : co.compression_gain_mono(ratio, thr, att, rel);
    g = attach(reduction, ba.linear2db(reduction) : meter) * ba.db2linear(makeup);
};

split = par(c, 2, fi.crossover3LR4(xLow, xHigh))   // lowL, midL, highL, lowR, midR, highR
      : ro.interleave(3, 2);                         // lowL, lowR, midL, midR, highL, highR

process = split : par(b, 3, compressBand(b)) :> par(c, 2, *(output));
