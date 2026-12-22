// Upward and downward multiband compressor
// The compressor that makes everything loud at once: in each of three bands,
// what is above a threshold comes down and what is below a second threshold
// comes up. Downward compression tames the peaks; upward compression, the
// less common half, raises the reverberation, the breath and the ends of
// notes. Between the two thresholds nothing happens. Pushed far in many
// bands, the pair gives the dense sound of electronic music.
//
// In decibels, with L the level of a band, the gain is
//   above the high threshold H:  -(L - H) * amount
//   below the low threshold B:   +(B - L) * amount, at most Max boost
// where the amount, 1 - 1/ratio, goes from 0 (nothing) to 1 (the level is
// held on the threshold). Left alone, the second line would lift the
// background noise of a pause by any amount: the boost is limited, and
// fades out over the 20 dB above the floor, below which there is nothing.
//
// The bands are not walls: a loud tone leaks into its neighbours, some 50 dB
// lower, and the upward half raises that too.
//
// Signal flow: input -> 3-band Linkwitz-Riley split -> per band: level (both
//              channels) -> dB -> gain -> smoothing -> * band -> band gain
//              -> sum -> mixed with the input split and summed, so that the
//              phases match -> output gain
// Techniques: a gain computer written in dB as a sum of two max(0, .) terms,
// attack and release chosen by the direction of the gain, fi.crossover3LR4,
// ro.interleave to pair the channels, a dry path through the same crossover
// (a dry signal taken before it would cancel some frequencies).

declare name "Upward/Downward Multiband";
declare description "Three-band compressor that lowers the loud parts and raises the quiet ones, with a noise floor and a phase-matched dry mix";
declare category "effects/dynamics";
declare tags "multiband, compressor, upward compression, downward compression, crossover, loudness, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

main(x) = vgroup("Multiband", hgroup("[0]Main", x));
depth   = main(hslider("[0]Depth [tooltip:mix of the compressed bands with the bands as they came]", 0.6, 0, 1, 0.01)) : si.smoo;
down    = main(hslider("[1]Downward", 0.75, 0, 1, 0.01)) : si.smoo;
raise   = main(hslider("[2]Upward", 0.5, 0, 1, 0.01)) : si.smoo;
boost   = main(hslider("[3]Max boost [unit:dB]", 18, 0, 36, 0.1)) : si.smoo;
times   = main(hslider("[4]Time [tooltip:scales every attack and release]", 1, 0.2, 5, 0.01));
output  = main(hslider("[5]Output [unit:dB]", -3, -24, 12, 0.1)) : ba.db2linear : si.smoo;

LOWMID = 150;
MIDHIGH = 2500;
FLOOR = -70;                               // dB, below it a band is left alone

band(b, x) = vgroup("Multiband", hgroup("[1]Bands", vgroup("[%b]Band %n", x))) with { n = b + 1; };
high(b)  = band(b, hslider("[0]High threshold [unit:dB]", -22, -60, 0, 0.1)) : si.smoo;
low(b)   = band(b, hslider("[1]Low threshold [unit:dB]", -38, -70, 0, 0.1)) : si.smoo;
trim(b)  = band(b, hslider("[2]Gain [unit:dB]", 0, -24, 24, 0.1)) : ba.db2linear : si.smoo;
meter(b) = band(b, vbargraph("[3]Gain change [unit:dB]", -36, 36));

// the lows need more time than the highs
attackOf(b)  = ba.take(b + 1, (0.030, 0.012, 0.005)) * times;
releaseOf(b) = ba.take(b + 1, (0.250, 0.150, 0.090)) * times;

// the gain in dB for a level in dB
gainFor(b, level) = lifted - max(0, level - high(b)) * down
with {
    threshold = min(low(b), high(b));
    lifted = min(boost, max(0, threshold - level) * raise) * fade;
    fade = max(0, min(1, (level - FLOOR) / 20));
};

// the mean power over a few milliseconds, then one gain for both channels.
// The gain falls with the attack time and rises with the release time.
compress(b, l, r) = l * g, r * g
with {
    power = (l * l + r * r) / 2 : si.smooth(ba.tau2pole(0.005 * times));
    level = 10 * log10(max(1e-12, power));
    follow(target) = loop ~ _
    with { loop(y) = target + (y - target) * ba.tau2pole(ba.if(target < y, attackOf(b), releaseOf(b))); };
    change = gainFor(b, level) : follow;
    g = attach(ba.db2linear(change), change : meter(b)) * trim(b);
};

split = par(ch, 2, fi.crossover3LR4(LOWMID, MIDHIGH)) : ro.interleave(3, 2);

// each band is mixed with itself before the sum
mixBand(b, l, r) = compress(b, l, r) : *(depth) + l * (1 - depth), *(depth) + r * (1 - depth);

process = split : par(b, 3, mixBand(b)) :> *(output), *(output);
