// Smooth versus interpolated delay
// Two ways of letting a delay time move without clicking, side by side on
// the same input, to hear the difference. The "Crossfade" line uses
// de.sdelay: when the time changes, it sets the new time on a second, idle
// delay line and crossfades to it, so the echo jumps to its new place
// without any change of pitch. The "Glide" line uses de.fdelay4, a delay
// read with 4th-order Lagrange interpolation, whose time slides smoothly
// to the new value: the repeat bends in pitch while the time moves, like a
// tape head being pushed. A third setting plays both, one on each side.
// de.sdelay treats its first time as a change: during the first crossfade
// after start-up it lets the input through undelayed, fading out, which is
// why it is used here outside any feedback loop.
//
// Signal flow: (L + R) / 2 -> sdelay (crossfade) -+
//              (L + R) / 2 -> fdelay4 (glide)    -+-> mode -> dry + mix * delayed
// Techniques: de.sdelay with an interpolation time given in ms and turned
// into samples with ba.sec2samp, de.fdelay4 (Lagrange interpolation, needs
// a delay above 1.5 samples), a glide smoother that starts from the default
// time instead of 0 (it smooths the distance to the default), si.smooth
// with ba.tau2pole, ba.selectn for the mode.

declare name "Smooth vs Interpolated Delay";
declare description "Compares a crossfading delay (de.sdelay, no pitch change) with a gliding Lagrange-interpolated delay (de.fdelay4)";
declare category "effects/delays";
declare tags "delay, sdelay, fdelay4, lagrange, interpolation, crossfade, doppler, comparison";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

timeMs = hslider("[0]Time [unit:ms] [tooltip:Delay time of both lines]", 300, 10, 2000, 1);
mode   = nentry("[1]Mode [style:menu{'Crossfade (sdelay)':0;'Glide (fdelay4)':1;'Both, L and R':2}]", 2, 0, 2, 1);
fadeMs = hslider("[2]Crossfade Time [unit:ms] [tooltip:How long de.sdelay takes to move to a new time]", 60, 1, 500, 1);
glideS = hslider("[3]Glide Time [unit:s] [tooltip:Time constant of the gliding line]", 0.4, 0.01, 3, 0.01);
mix    = hslider("[4]Mix", 0.5, 0, 1, 0.01) : si.smoo;

MAXD = 2 ^ 19; // samples: 2 s at 192 kHz is 384000

// Crossfading line: sdelay takes whole samples; the interpolation time is
// also in samples
crossfadeLine = de.sdelay(MAXD, ba.sec2samp(fadeMs / 1000) : max(1),
                          ba.sec2samp(timeMs / 1000) : int);

// Gliding line: si.smooth starts from 0, so it smooths the distance to the
// default time; at start-up the delay already sits at 300 ms
glideLine = de.fdelay4(MAXD, ba.sec2samp(glidedMs / 1000) : max(2))
with {
    defaultMs = 300;
    glidedMs = defaultMs + (timeMs - defaultMs : si.smooth(ba.tau2pole(glideS)));
};

// the two lines on one input; the mode picks one, or one per side
delayed(x) = x <: crossfadeLine, glideLine <: pick(0), pick(1)
with {
    pick(side, a, b) = ba.selectn(3, int(mode), a, b, select2(side, a, b));
};

// the lines read the mid signal; the dry signal keeps its stereo image
process(l, r) = (l + r) / 2 : delayed : mixer
with {
    mixer(dl, dr) = l * (1 - mix) + dl * mix, r * (1 - mix) + dr * mix;
};
