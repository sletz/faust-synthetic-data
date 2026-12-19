// Beat repeater
// A tempo-synced stutter effect: while Repeat is on, the last slice of audio
// (a quarter, eighth, sixteenth or thirty-second note at the given tempo) is
// played again and again, as DJ and glitch plugins do. Each repeat can be
// shortened (Length) for a gated stutter and can fade a little more than the
// previous one (Decay). Short ramps at both ends of every slice avoid clicks.
// When Repeat is off the input passes unchanged.
//
// Signal flow: input -> rwtable (frozen while repeating)
//              -> read at start + (t mod slice) -> slice envelope
//              -> crossfade with the dry input
// Techniques: ba.tempo for the beat length in samples, a menu built with
// nentry and [style:menu], ba.latch to capture the buffer position when Repeat
// is pressed, a counter reset by the rising edge (~ and *), int arithmetic
// and % for the slice position, a trapezoidal envelope built from min, pow
// for the per-repeat decay, si.smoo to switch between dry and repeat.

declare name "Beat Repeater";
declare description "Tempo-synced stutter that repeats the last note value of audio, with gate length and decay";
declare category "effects/pitch-and-time";
declare tags "beat repeat, stutter, glitch, tempo, rwtable, slice";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

repeat   = checkbox("[0]Repeat");
bpm      = hslider("[1]Tempo [unit:BPM]", 120, 60, 200, 0.1);
division = nentry("[2]Division [style:menu{'1/4':0;'1/8':1;'1/16':2;'1/32':3}]", 2, 0, 3, 1);
lengthPc = hslider("[3]Length [unit:%]", 100, 10, 100, 1) / 100;
decay    = hslider("[4]Decay per repeat [unit:dB]", 0, -6, 0, 0.1);

N = 262144; // about 5.4 s at 48 kHz: room for a quarter note at 60 BPM

// slice length in samples: a quarter note divided by 1, 2, 4 or 8
slice = max(64, int(ba.tempo(bpm) / (2 ^ division)));

// the input is written until Repeat is pressed, then into a spare cell
writePos   = (+(1 - repeat) : %(N)) ~ _;
writeIndex = select2(repeat, writePos, N);

// samples since Repeat was pressed (reset to 0 on the rising edge)
onset   = repeat > repeat';
elapsed = (+(1) : *(1 - onset)) ~ _;

// the slice to repeat ends where the writing stopped
sliceStart = writePos : ba.latch(repeat);
inSlice    = elapsed % slice;           // position inside the slice
repeatNum  = int(elapsed / slice);      // 0 for the first repeat

readIndex = (sliceStart - slice + inSlice + N) % N;

// trapezoid: 1.5 ms ramps, then silence after Length of the slice
envelope = min(1, min(inSlice, gateEnd - inSlice) / ramp) : max(0)
with {
    ramp = 0.0015 * ma.SR;
    gateEnd = lengthPc * slice;
};

repeated(x) = rwtable(N + 1, 0.0, writeIndex, x, readIndex)
            * envelope * ba.db2linear(decay * repeatNum);

process(x) = x * (1 - f) + repeated(x) * f
with {
    f = repeat : si.smoo;
};
