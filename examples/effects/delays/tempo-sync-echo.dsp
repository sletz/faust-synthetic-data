// Tempo-synced echo
// An echo whose time follows a tempo in BPM and a note value (quarter,
// dotted eighth, eighth, eighth triplet, sixteenth), built on the library's
// ef.echo, a recirculating delay that returns the input plus its repeats.
// The input is first band-limited (high-pass and low-pass) so that the
// repeats stay out of the way of the dry sound; subtracting that filtered
// input from the output of ef.echo leaves the repeats alone, which are then
// mixed with the untouched dry signal. Two channels with a slightly longer
// right time give a wide stereo echo (not a ping-pong). ef.echo reads its
// delay at a whole number of samples: a tempo change moves the repeats at
// once, like the tempo knob of a digital delay, so it is not smoothed.
//
// Signal flow: x -> HP -> LP -> ef.echo -> (- its input) = repeats
//              out = dry + level * repeats  (per channel)
// Techniques: ef.echo(maxDuration, duration, feedback) with times in
// seconds, beat length 60 / BPM, ba.selectn for the note value, isolating
// the wet part of an effect that includes its dry signal by subtraction,
// fi.highpass and fi.lowpass as a tone control on the echoes.

declare name "Tempo-Synced Echo";
declare description "Stereo echo synced to a tempo and a note value, with band-limited repeats, built on ef.echo";
declare category "effects/delays";
declare tags "delay, echo, tempo, bpm, sync, stereo, feedback";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

bpm      = hslider("[0]Tempo [unit:BPM]", 120, 40, 240, 0.1);
division = nentry("[1]Note [style:menu{'1/4':0;'1/8 dotted':1;'1/8':2;'1/8 triplet':3;'1/16':4}]", 1, 0, 4, 1);
feedback = hslider("[2]Feedback", 0.45, 0, 0.9, 0.01) : si.smoo;
spread   = hslider("[3]Stereo Offset [unit:ms] [tooltip:Extra time of the right channel]", 12, 0, 40, 1);
lowCut   = hslider("[4]Low Cut [unit:Hz] [scale:log]", 250, 20, 2000, 1);
highCut  = hslider("[5]High Cut [unit:Hz] [scale:log]", 4000, 1000, 16000, 1);
level    = hslider("[6]Echo Level [unit:dB]", -6, -40, 6, 0.1) : ba.db2linear : si.smoo;

// length of the chosen note value, in beats (a quarter note is one beat)
beats = ba.selectn(5, int(division), 1, 0.75, 0.5, 1/3, 0.25);
echoTime = 60 / bpm * beats; // seconds: 1.5 s at most (40 BPM, quarter)

MAXTIME = 2; // seconds of delay memory, with room for the stereo offset

// repeats of one channel; ef.echo outputs x + repeats
repeats(offset) = tone <: ef.echo(MAXTIME, echoTime + offset, feedback), _ : -
with {
    tone = fi.highpass(2, lowCut) : fi.lowpass(2, highCut);
};

process = channel(0), channel(spread / 1000)
with {
    channel(offset, x) = x + level * (x : repeats(offset)) : *(0.7);
};
