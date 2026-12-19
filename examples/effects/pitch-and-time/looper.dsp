// Looper
// A single-track live looper. Turn Record on to capture a phrase and off to
// close the loop: its length is the time Record was on, and it starts playing
// at once. Overdub layers the input on top of the loop while it plays, with a
// feedback amount that lets old layers fade; Clear empties the loop, Mute
// silences it without losing it. The input is always heard, so the looper is
// transparent until something is recorded.
//
// Signal flow: input -> rwtable (record or overdub at the play position)
//              -> loop out; output = input * monitor + loop * level
// Techniques: a two-state recursion (position, length) written with ~ and
// ba.if, rwtable as the loop memory, writes delayed by one sample (') so the
// overdub can read the old content and write it back with the input added
// without an instantaneous loop, a spare table cell for "no write",
// edge detection with x > x' and ba.impulsify, short si.smooth ramps on the
// output gains.

declare name "Looper";
declare description "Live looper with record, overdub with feedback, clear and mute, built on rwtable";
declare category "effects/pitch-and-time";
declare tags "looper, loop, overdub, rwtable, live, sampler";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

record   = checkbox("[0]Record");
overdub  = checkbox("[1]Overdub");
clear    = button("[2]Clear");
mute     = checkbox("[3]Mute loop");
keep     = hslider("[4]Overdub feedback", 0.9, 0, 1, 0.01);
loopGain = hslider("[5]Loop level [unit:dB]", 0, -40, 6, 0.1) : ba.db2linear;
monitor  = hslider("[6]Input monitor [unit:dB]", 0, -60, 0, 0.1) : ba.db2linear : si.smoo;

N = 524288; // up to about 11 s at 48 kHz

recStart = record > record'; // first sample of a new recording
clearHit = clear : ba.impulsify;

// pos: where the loop is read (and written); len: loop length in samples,
// 0 when the loop is empty. Both are updated once per sample.
transport = step ~ (_, _)
with {
    step(pos, len) = newPos, newLen
    with {
        newPos = ba.if(recStart | clearHit, 0,
                 ba.if(record, min(pos + 1, N - 1),
                 ba.if(len > 0, (pos + 1) % max(1, len), 0)));
        newLen = ba.if(clearHit, 0, ba.if(record, newPos + 1, len));
    };
};
pos = transport : _, !;
len = transport : !, _;

playing = (len > 0) & (record == 0);

// What is written at the previous position: the input while recording,
// the old content times feedback plus the input while overdubbing.
loop(x) = memory ~ _
with {
    memory(old) = rwtable(N + 1, 0.0, writeIndex, value, pos)
    with {
        writing    = record | (overdub & playing);
        writeIndex = select2(writing', N, pos');
        value      = select2(record', old * keep + x', x');
    };
};

process(x) = x * monitor + loop(x) * loopGain * gate
with {
    // a 2 ms ramp when the loop starts or is cleared, a slower one for Mute
    gate = (playing : si.smooth(ba.tau2pole(0.002))) * (1 - mute : si.smoo);
};
