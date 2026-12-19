// Canon built by pattern matching
// A short melody played as a round: N voices enter one after the other,
// each a few steps behind the previous one and transposed, each with its
// own waveform, panned across the stereo field. The whole structure is
// built at compile time by pattern matching, Faust's way of writing
// functions by cases on their arguments:
//   - rules on integers: `voices(1) = ...; voices(n) = ...;` builds the
//     N voices recursively, voice n being added to the n - 1 others. The
//     rules are tried in order, so the constant case comes first.
//   - a `case { (0) => ...; (1) => ...; (n) => ...; }` expression: the same
//     thing as an anonymous function, here to choose the waveform of a voice
//     (sine, triangle, square, then again).
//   - rules on lists: a Faust list (a, b, c) is the nested pair
//     (a, (b, c)), so `size((x, xs)) = 1 + size(xs); size(x) = 1;` counts
//     its elements, and `item(0, (x, xs)) = x; item(i, (x, xs)) = item(i - 1, xs);`
//     reads one (ba.count and ba.take do the same in the libraries).
// The arguments of pattern matching must be known at compile time: N, the
// melody and the voice numbers. Run-time choices (which note plays now)
// use ba.selectn. Changing N or the melody rebuilds a different circuit.
//
// Signal flow: clock -> step counter -> per voice: note index (delayed by
//   n x lag steps) -> melody lookup + transposition -> waveform -> pluck
//   envelope -> pan -> stereo sum
// Techniques: pattern matching on integers and on lists, a case
// expression, recursive construction of N voices, ba.selectn, a clock
// written from a wrapped phase, en.ar.

declare name "Pattern Matching Canon";
declare description "A round of N voices built at compile time with pattern matching on integers and lists";
declare category "generative";
declare tags "pattern matching, case, recursion, canon, round, sequencer, list";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// ---------------- compile-time material
N = 4;                                                // number of voices
melody = (0, 2, 4, 5, 7, 5, 4, 2, 0, 4, 7, 12, 7, 4, 2, -1);   // semitones
transpositions = (0, 7, 12, -12);                     // one per voice (cycled)

// list functions written by pattern matching
size((x, xs)) = 1 + size(xs);
size(x) = 1;
item(0, (x, xs)) = x;
item(0, x) = x;                                       // last element
item(i, (x, xs)) = item(i - 1, xs);

L = size(melody);                                     // 16, at compile time

// waveform of voice n, an anonymous function defined by cases
timbre = case {
    (0) => os.osc;
    (1) => os.triangle;
    (2) => os.square;
    (n) => timbre(n % 3);
};

// ---------------- controls
tempo = hslider("[0]Tempo [unit:BPM]", 100, 40, 200, 1);
lag   = nentry("[1]Entry delay [unit:steps]", 4, 1, 8, 1) : int;
root  = hslider("[2]Root [unit:MIDI]", 60, 36, 72, 1);
decay = hslider("[3]Decay [unit:s]", 0.4, 0.05, 2, 0.01);
volume = hslider("[4]Volume [unit:dB]", -6, -40, 0, 0.1) : ba.db2linear : si.smoo;

// ---------------- clock: eighth notes, a tick on the first sample
phase = (+(tempo / 60 * 2 / ma.SR) : wrap) ~ _ with { wrap(x) = x - floor(x); };
tick  = (phase < phase') | (1 - 1');
step  = (+(tick) ~ _) - 1;                            // 0, 1, 2, ... at each tick

// ---------------- one voice of the round
voice(n) = sig * en.ar(0.003, decay, tick * playing) * (2 / N) <: *(1 - pan), *(pan)
with {
    playing = step >= n * lag;                        // enters after n x lag steps
    index = (step - n * lag) % L : max(0);            // note index, 0..L-1
    note  = melody : ba.selectn(L, index);             // run-time lookup
    freq  = ba.midikey2hz(root + note + item(n % size(transpositions), transpositions));
    sig   = timbre(n)(freq) * 0.6;
    pan   = (n + 0.5) / N;                            // spread left to right
};

// N voices built recursively: rules on integers, constant case first
voices(1) = voice(0);
voices(n) = voices(n - 1), voice(n - 1) :> _, _;

process = voices(N) : par(i, 2, *(volume));
