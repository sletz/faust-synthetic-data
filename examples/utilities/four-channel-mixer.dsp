// Four-channel mixer
// A small mixing desk: four mono inputs, each with a fader, a pan knob, a
// mute and a solo switch and a level meter, summed to a stereo bus with a
// master fader. As on a console, pressing any solo silences every channel
// that is not soloed, and mute always wins. Four inputs, two outputs.
//
// Signal flow: in i -> fader -> (mute / solo gate) -> meter -> pan -> L, R
//              bus L, R = sum of the channels -> master fader -> out
// Techniques: par over the channels with a vgroup per channel and %i in
// the labels, the solo logic computed from all the solo buttons with sum,
// equal-power pan with sin/cos, si.smoo on every gain (the mute and solo
// switches fade in 20 ms instead of clicking), :> to sum the stereo pairs,
// a peak meter written with ~ and attached to each strip.

declare name "Four-Channel Mixer";
declare description "Four mono channels with fader, pan, mute, solo and meter, mixed to a stereo bus";
declare category "utilities";
declare tags "mixer, fader, pan, mute, solo, bus, meter";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

nChannels = 4;

strip(i, x) = hgroup("[0]Channels", vgroup("[%i]Ch %n", x)) with { n = i + 1; };

fader(i) = strip(i, vslider("[3]Level [unit:dB]", -6, -70, 6, 0.1)) : ba.db2linear;
pan(i)   = strip(i, hslider("[0]Pan", 0, -1, 1, 0.01)) : si.smoo;
mute(i)  = strip(i, checkbox("[1]Mute"));
solo(i)  = strip(i, checkbox("[2]Solo"));

master = vslider("[1]Master [unit:dB]", 0, -70, 6, 0.1) : ba.db2linear : si.smoo;

anySolo = sum(i, nChannels, solo(i)) > 0;

// 1 when channel i should be heard
open(i) = (1 - mute(i)) * ((anySolo == 0) | solo(i));

// fader and switches combined in one smoothed gain
gain(i) = fader(i) * open(i) : si.smoo;

// peak meter with a 20 dB per second fall
meter(i) = _ <: attach(_, abs : max ~ *(fall) : max(0.001) : ba.linear2db
                      : strip(i, vbargraph("[4]Peak [unit:dB]", -60, 6)))
with {
    fall = ba.db2linear(-20 / ma.SR);
};

panner(p) = _ <: *(cos(a)), *(sin(a)) with { a = (p + 1) * ma.PI / 4; };

channel(i) = *(gain(i)) : meter(i) : panner(pan(i));

process = par(i, nChannels, channel(i)) :> *(master), *(master);
