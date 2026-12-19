// Haas doubler
// A mono source made wide with fixed short delays, as studio doublers do.
// The right channel is a copy of the source delayed by a few milliseconds:
// under about 30 ms the ear does not hear an echo but places the sound
// towards the side that arrives first (the precedence or Haas effect). Two
// more taps, at a different time on each side, thicken the sound like a
// second take, and a quiet slapback far behind adds depth. All the delay
// times are constants fixed at initialisation, written with the @
// primitive; only gains move, so nothing clicks.
//
// Signal flow: x = (L + R) / 2
//              L = x + double * x@tapL + slap * x@slapL
//              R = mix(x, x@haas, width) + double * x@tapR + slap * x@slapR
// Techniques: the @ primitive with constant delays computed from ma.SR by
// ba.sec2samp (no delay-line function needed), crossfading between an
// undelayed and a delayed copy to set the width without moving a delay
// time, si.smoo on every gain.

declare name "Haas Doubler";
declare description "Mono-to-stereo widener: a Haas-delayed right channel, doubling taps and a slapback, with fixed @ delays";
declare category "effects/delays";
declare tags "delay, haas, precedence, doubler, stereo, widener, slapback";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

width  = hslider("[0]Width [tooltip:0 = mono, 1 = right channel fully Haas-delayed]", 0.7, 0, 1, 0.01) : si.smoo;
double = hslider("[1]Doubling [unit:dB]", -12, -40, 0, 0.1) : ba.db2linear : si.smoo;
slap   = hslider("[2]Slapback [unit:dB]", -24, -60, -6, 0.1) : ba.db2linear : si.smoo;
level  = hslider("[3]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

// fixed delays, in samples at the running rate; @ needs whole samples
ms(t) = ba.sec2samp(t / 1000) : int;
haasDelay  = ms(16);
tapLeft    = ms(23);
tapRight   = ms(31);
slapLeft   = ms(110);
slapRight  = ms(127);

leftOut(x)  = x + double * x@tapLeft + slap * x@slapLeft;
rightOut(x) = direct + double * x@tapRight + slap * x@slapRight
with {
    direct = x * (1 - width) + x@haasDelay * width;
};

// a stereo input is folded to mono first: the effect makes width from one source
process(l, r) = (l + r) / 2 <: leftOut, rightOut : *(level), *(level);
