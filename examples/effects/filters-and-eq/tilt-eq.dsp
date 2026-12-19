// Tilt equalizer
// A one-knob tone control that tilts the whole spectrum around a pivot
// frequency: turning it one way makes the sound brighter (highs up, lows
// down), the other way darker, by the same number of decibels on each
// side. Mastering and channel-strip tone controls often work this way
// because it changes the balance without changing the loudness much.
//
// Signal flow: input -> one-pole low-pass at the pivot -> lows
//              input - lows -> highs
//              lows * gain(-tilt/2) + highs * gain(+tilt/2) -> output
// Techniques: a one-pole low-pass written from primitives
// (y = y' + a (x - y') with the ~ operator and a = 1 - exp(-2 pi fc / SR)),
// its complementary high-pass obtained by subtraction so that the two
// bands always sum back to the input, gains in dB converted with
// ba.db2linear and smoothed, par() for stereo.

declare name "Tilt EQ";
declare description "Stereo tilt equalizer that brightens or darkens the spectrum around a pivot frequency";
declare category "effects/filters-and-eq";
declare tags "eq, tilt, tone, one-pole, mastering, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tilt  = hslider("[0]Tilt [unit:dB] [tooltip:positive is brighter]", 3, -6, 6, 0.1) : si.smoo;
pivot = hslider("[1]Pivot [unit:Hz] [scale:log]", 800, 200, 4000, 1) : si.smoo;
level = hslider("[2]Output [unit:dB]", -3, -12, 6, 0.1) : ba.db2linear : si.smoo;

// one-pole low-pass: the output moves a fraction a of the way to the input
onePoleLP(fc) = loop ~ _
with {
    a = 1 - exp(-2 * ma.PI * fc / ma.SR);
    loop(previous, x) = previous + a * (x - previous);
};

lowGain  = ba.db2linear(-tilt / 2);
highGain = ba.db2linear(tilt / 2);

tiltEq(x) = lows * lowGain + highs * highGain
with {
    lows  = x : onePoleLP(pivot);
    highs = x - lows;   // complementary: lows + highs = x
};

process = par(c, 2, tiltEq : *(level));
