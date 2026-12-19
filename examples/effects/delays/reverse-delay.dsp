// Reverse delay
// Plays the input backwards in chunks: each chunk of the last few hundred
// milliseconds is read from its end to its start, so notes swell in instead
// of fading out. A read position that moves backwards through a delay line is
// a delay that grows by two samples per sample: it goes from 0 to two chunk
// lengths during one chunk. Two such readers, half a chunk apart, are faded
// in and out with sin^2 windows, whose sum is always 1, so the jump at the
// end of each chunk is never heard. A feedback path sends the reversed sound
// back in, for cascades of backward echoes.
//
// Signal flow: input -> (+ feedback) -> delay line -> reader A (window A)
//                                                   + reader B (window B)
//              -> feedback; output = dry + mix * reversed
// Techniques: written from the primitives: a sample counter with ~ and %,
// integer delays with @ (exact, the read speed is an integer), sin^2
// crossfade windows, min/max to give the compiler the bound of the delay.

declare name "Reverse Delay";
declare description "Backward-playing delay built from two windowed readers moving backwards through a delay line";
declare category "effects/delays";
declare tags "delay, reverse, backwards, crossfade, primitives, feedback";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

chunkMs  = hslider("[0]Chunk [unit:ms]", 400, 50, 1000, 1);
feedback = hslider("[1]Feedback", 0.3, 0, 0.9, 0.01);
mix      = hslider("[2]Mix", 0.6, 0, 1, 0.01) : si.smoo;

MAXCHUNK = 2 ^ 17;           // samples, bounds the chunk at any rate
MAXDELAY = 2 * MAXCHUNK;     // a reader goes back up to two chunks

// chunk length in samples, a whole number
chunk = int(chunkMs * ma.SR / 1000) : max(2) : min(MAXCHUNK);

// position inside the chunk: 0, 1, ..., chunk - 1, 0, 1, ...
counter = (+(1) : %(chunk)) ~ _;

// one backward reader at a phase offset (0 or 1/2 of a chunk)
reader(offset) = @(d) * window
with {
    pos    = (counter + int(offset * chunk)) % chunk;
    d      = 2 * pos : max(0) : min(MAXDELAY);
    window = sin(ma.PI * pos / chunk) ^ 2;
};

reverse = _ <: reader(0), reader(0.5) :> _;

reverseEcho = (+ : reverse) ~ *(feedback);

process = _ <: _, (reverseEcho : *(mix)) :> *(0.7);
