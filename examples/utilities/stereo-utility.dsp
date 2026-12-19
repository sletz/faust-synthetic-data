// Stereo utility (trim, polarity, DC blocker, balance, mono)
// The small "utility" plugin found on every DAW track: it removes a DC
// offset, trims the gain, flips the polarity of either channel, swaps the
// channels, balances them with an equal-power law, sums them to mono when
// asked (to check mono compatibility) and mutes without a click. Each
// stage is written from the primitives.
//
// Signal flow: L, R -> DC blocker -> polarity -> swap -> mono sum
//              -> balance -> trim and mute -> L, R
// Techniques: a first-order DC blocker y = x - x' + p y' with ~ (its pole
// set for a -3 dB point near 10 Hz at any sample rate), select2 for the
// switches (polarity as a sign, swap as a crossing), an equal-power balance
// law with cos/sin normalized to unity at the centre, si.smoo on every gain
// so that switches fade instead of clicking.

declare name "Stereo Utility";
declare description "Track utility: DC blocker, trim, polarity per channel, swap, mono and equal-power balance";
declare category "utilities";
declare tags "utility, gain, trim, polarity, dc blocker, balance, mono";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

trim      = hslider("[0]Trim [unit:dB]", 0, -40, 24, 0.1);
balance   = hslider("[1]Balance", 0, -1, 1, 0.01) : si.smoo;
dcOn      = checkbox("[2]DC blocker");
invertL   = checkbox("[3]Invert left");
invertR   = checkbox("[4]Invert right");
swap      = checkbox("[5]Swap channels");
mono      = checkbox("[6]Mono");
mute      = checkbox("[7]Mute");

// first-order DC blocker: a zero at dc and a pole just inside the unit circle
dcBlocker = _ <: _, (difference : + ~ *(pole)) : select2(dcOn)
with {
    pole = exp(-2 * ma.PI * 10 / ma.SR);
    difference(x) = x - x';
};

// polarity: multiply by +1 or -1, smoothed to fade through zero
polarity(flip) = *(1 - 2 * flip : si.smoo);

// swap: crossfade between the straight and the crossed pair
swapper(l, r) = l * (1 - s) + r * s, r * (1 - s) + l * s
with {
    s = swap : si.smoo;
};

// mono: both channels become their average
monoSum(l, r) = l * (1 - m) + avg * m, r * (1 - m) + avg * m
with {
    m = mono : si.smoo;
    avg = (l + r) / 2;
};

// equal-power balance, scaled so that both gains are 1 at the centre
balancer(l, r) = l * cos(a) * sqrt(2), r * sin(a) * sqrt(2)
with {
    a = (balance + 1) * ma.PI / 4;
};

outGain = ba.db2linear(trim) * (1 - mute) : si.smoo;

process = (dcBlocker : polarity(invertL)), (dcBlocker : polarity(invertR))
        : swapper : monoSum : balancer
        : *(outGain), *(outGain);
