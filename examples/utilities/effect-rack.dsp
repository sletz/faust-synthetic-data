// Effect rack
// Four small effects in a row, each in a slot with its own bypass and dry/wet
// mix. The slot, the stereo version, the mid/side version and the repeats are
// functions that take an effect and return an effect: what surrounds an effect
// is written once, and any block with one input and one output can go inside.
//
// Signal flow: stereo input -> slot 1: tremolo, on both channels
//   -> slot 2: saturator on the mid, treble cut on the side
//   -> slot 3: echo whose repeats go through a band-pass filter
//   -> slot 4: a comb on each side, tuned a little apart -> level -> output
// Techniques: higher-order functions (a block passed as an argument), partial
// application, par over the two channels, a slot number in the labels (%n),
// a loop that contains the effect it is given.

declare name "Effect Rack";
declare description "Rack of four effects built from functions that take an effect as argument: slot with bypass and mix, stereo, mid/side, filtered repeats";
declare category "utilities";
declare tags "higher-order function, bypass, dry/wet, mid-side, effect chain, stereo, echo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

level = hslider("[9]Level [unit:dB]", -3, -60, 6, 0.1) : ba.db2linear : si.smoo;

// ---------------- functions that take effects and return an effect

// the same effect (1 -> 1) on both channels
stereo(fx) = par(ch, 2, fx);

// one effect on the sum of the channels, another on their difference
midSide(mid, side) = encode : mid, side : encode : /(2), /(2)
with { encode = _, _ <: +, -; };

// repeats every t seconds; each one goes through fx once more
repeats(t, gain, fx) = + ~ (@(ba.sec2samp(t) - 1) : fx : *(gain));

// a stereo effect behind its own switch and mix; both are smoothed, so the
// bypass does not click
slot(n, fx) = _, _ <: stereo(*(1 - wet)), (fx : stereo(*(wet))) :> _, _
with {
    row(x) = hgroup("[%n]Slot %n", x);
    on  = row(checkbox("[0]Bypass")) == 0;
    mix = row(hslider("[1]Mix", 0.5, 0, 1, 0.01));
    wet = mix * on : si.smoo;
};

// ---------------- the effects themselves know nothing about all that

tremolo   = *(0.5 + 0.5 * os.osc(5));
saturator = *(3) : ma.tanh : *(0.6);
telephone = fi.highpass(1, 400) : fi.lowpass(1, 2500);
comb(f)   = _ * 0.5 : repeats(1 / f, 0.7, fi.lowpass(1, 5000));

process = slot(1, stereo(tremolo))
        : slot(2, midSide(saturator, fi.lowpass(1, 3000)))
        : slot(3, stereo(repeats(0.3, 0.5, telephone)))
        : slot(4, (comb(220), comb(221.5)))
        : stereo(*(level));
