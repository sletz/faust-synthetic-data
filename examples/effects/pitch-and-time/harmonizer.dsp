// Three-voice harmonizer
// Adds three pitch-shifted copies of the input to the dry signal, each with
// its own interval, level, pan position and short delay, as in the studio
// harmonizers used on vocals and guitars. The default intervals stack a major
// third and a fifth above the input and an octave below it, which turns a
// single note into a major chord.
//
// Signal flow: (L + R) / 2 -> 3 x [delay -> pitch shift -> level -> pan]
//              -> sum with the dry stereo signal
// Techniques: ef.transpose_windowed with three overlapping Hann-windowed taps
// (smoother than two taps for large intervals), par over the voices with a
// per-voice hgroup, equal-power panning with sin/cos, si.smoo on levels and
// pans, de.delay for a small pre-delay per voice that loosens the chord.

declare name "Harmonizer";
declare description "Three-voice harmonizer with interval, level, pan and pre-delay per voice";
declare category "effects/pitch-and-time";
declare tags "harmonizer, pitch shifter, chord, voices, transpose, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

nVoices = 3;
windowLength = 2048; // samples per grain window of the shifters

dry = hslider("[0]Dry [unit:dB]", -3, -60, 0, 0.1) : ba.db2linear : si.smoo;

// default settings of each voice: interval, level, pan, pre-delay
defaultInterval(0) = 4;   defaultInterval(1) = 7;    defaultInterval(2) = -12;
defaultPan(0) = -0.6;     defaultPan(1) = 0.6;       defaultPan(2) = 0;
defaultDelay(0) = 12;     defaultDelay(1) = 23;      defaultDelay(2) = 0;

// the controls of voice i, in a column of their own
g(i, x) = hgroup("[1]Voices", vgroup("[%j]Voice %j", x)) with { j = i + 1; };
interval(i) = g(i, hslider("[0]Interval [unit:semitones]", defaultInterval(i), -24, 24, 1));
level(i)    = g(i, hslider("[1]Level [unit:dB]", -9, -60, 0, 0.1)) : ba.db2linear : si.smoo;
pan(i)      = g(i, hslider("[2]Pan", defaultPan(i), -1, 1, 0.01)) : si.smoo;
delayMs(i)  = g(i, hslider("[3]Delay [unit:ms]", defaultDelay(i), 0, 50, 1));

// equal-power pan: -1 is left, +1 is right, the power stays constant
panner(p) = _ <: *(cos(a)), *(sin(a)) with { a = (p + 1) * ma.PI / 4; };

voice(i) = de.delay(4096, delaySamples)
         : ef.transpose_windowed(3, windowLength, interval(i))
         : *(level(i))
         : panner(pan(i))
with {
    delaySamples = int(delayMs(i) * 0.001 * ma.SR);
};

harmony = par(i, nVoices, voice(i)) :> _, _;

process = _, _ <: (*(dry), *(dry)), ((+ : *(0.5)) <: harmony) :> _, _;
