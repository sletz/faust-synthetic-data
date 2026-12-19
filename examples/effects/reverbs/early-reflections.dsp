// Early reflections
// The first echoes of a room, before the dense reverberant tail: the sound
// bounces once or twice off the walls, floor and ceiling and reaches each ear
// as a handful of distinct, quiet copies 5 to 80 ms after the direct sound.
// They tell the ear the size and shape of the room. This program reads a
// tapped delay line at eight times per ear, taken from a small table that
// imitates the first reflections of a rectangular room; each tap is
// attenuated as 1/distance and darkened by air absorption, more for the
// later taps. A size control stretches all the times, so the same pattern
// describes a booth or a hall. It can be used alone, to place a dry sound in
// a space, or in front of a late reverb.
//
// Signal flow: (L + R) / 2 -> pre-delay -> 8 taps for L, 8 taps for R
//              -> each tap: gain 1/distance -> air low-pass -> sum per ear
//              -> output = dry + level * reflections
// Techniques: one delay line read by many de.fdelay taps (the compiler shares
// the buffer), tables of tap times and gains as lists read with ba.take, par
// and :> to sum the taps, a one-pole low-pass per tap whose cutoff falls with
// the tap distance.

declare name "Early Reflections";
declare description "Stereo early-reflection generator: a tapped delay line with distance gains and air absorption";
declare category "effects/reverbs";
declare tags "reverb, early reflections, tapped delay, room, multi-tap, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

NTAPS = 8;

size     = hslider("[0]Room Size", 1, 0.3, 3, 0.01) : si.smoo;
predelay = hslider("[1]Pre-delay [unit:ms]", 5, 0, 50, 0.1) : si.smoo;
air      = hslider("[2]Air Absorption", 0.5, 0, 1, 0.01) : si.smoo;
level    = hslider("[3]Level", 0.7, 0, 1, 0.01) : si.smoo;
dry      = hslider("[4]Dry", 0.7, 0, 1, 0.01) : si.smoo;

// reflection times in ms for a medium room (size 1), different per ear
timesL = (7.1, 11.9, 17.3, 23.0, 31.7, 41.3, 53.9, 67.1);
timesR = (8.3, 13.7, 19.1, 26.5, 29.3, 44.9, 58.1, 71.5);
// relative gains: some walls reflect more than others; signs from the walls
gainsL = (0.84, -0.66, 0.59, 0.48, -0.41, 0.35, 0.27, -0.22);
gainsR = (0.80, 0.70, -0.55, 0.50, 0.39, -0.33, 0.29, 0.20);

MAXDELAY = 2 ^ 16; // samples: (71.5 * 3 + 50) ms at 192 kHz is 50784

// one reflection: delayed, attenuated with distance, darkened by the air
reflection(ms, g) = de.fdelay(MAXDELAY, t * ma.SR / 1000) : *(g / size) : airLP
with {
    t = predelay + ms * size;
    // the further the reflection, the lower the cutoff
    fc = 16000 / (1 + air * ms * size / 10);
    p = exp(-2 * ma.PI * fc / ma.SR);
    airLP = *(1 - p) : + ~ *(p);
};

ear(times, gains) = _ <: par(i, NTAPS, reflection(ba.take(i + 1, times), ba.take(i + 1, gains)))
                  :> *(0.5);

process(l, r) = (l + r) / 2 <: ear(timesL, gainsL), ear(timesR, gainsR)
              : *(level) + l * dry, *(level) + r * dry : *(0.8), *(0.8);
