// Live granulator
// A granulator for a live input. The input is written continuously into a
// ring buffer; four overlapping grains read it back behind the write head,
// each with its own random extra delay, pitch deviation and stereo position,
// chosen when the grain starts. Grains can be transposed: a grain read faster
// than it was written starts further back so that it never overtakes the
// write head. Part of the grains is fed back into the buffer, so that grains
// of grains build up into a cloud.
//
// Signal flow: input + feedback -> tanh -> ring buffer (rwtable)
//              4 grains: phasor -> latch random delay / pitch / pan
//              -> read buffer -> Hann window -> pan -> sum
//              output = dry + mix * grains
// Techniques: rwtable as a ring buffer written by a sample counter (one table
// per grain, since a table has a single read index), read index computed
// from the grain phase and the transposition ratio, ba.latch on the start
// of each grain, no.noises, a Hann window, the ~ operator for the feedback.

declare name "Live Granulator";
declare description "Granulator of a live input: ring buffer, four overlapping grains with random delay, pitch and panning, and feedback";
declare category "synthesizers/granular";
declare tags "granular, live input, grains, ring buffer, rwtable, pitch shift, feedback, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

delayMs  = hslider("[0]Delay [unit:ms]", 120, 10, 500, 1);
randomMs = hslider("[1]Random Delay [unit:ms]", 80, 0, 200, 1);
grainMs  = hslider("[2]Grain Size [unit:ms]", 90, 20, 200, 1);
pitch    = hslider("[3]Pitch [unit:st]", 0, -12, 12, 0.1);
spray    = hslider("[4]Pitch Spray [unit:st]", 0.2, 0, 7, 0.01);
feedback = hslider("[5]Feedback", 0.3, 0, 0.9, 0.01);
mix      = hslider("[6]Mix", 0.6, 0, 1, 0.01) : si.smoo;

size = 65536;   // ring buffer length in samples (1.36 s at 48 kHz)
G = 4;          // grain slots

writeIndex = (+(1) : %(size)) ~ _;
ms2samp(ms) = ms * ma.SR / 1000;
grainLen = ms2samp(grainMs);
master = os.lf_sawpos(1000 / grainMs);

// one grain: reads the buffer written with `x`, outputs a stereo pair
grain(k, x) = rwtable(size, 0.0, writeIndex, x, readIndex) * window
            : sp.panner(0.5 + 0.45 * pan)
with {
    phase = ma.frac(master + k / G);
    begins = phase < phase';
    hold(n) = n : ba.latch(begins);
    ratio = ba.semi2ratio(pitch + spray * hold(no.noises(3 * G, k)));
    // the read head moves at `ratio` samples per sample during the grain
    travel = grainLen * (max(ratio - 1, 0) * (1 - phase) + max(1 - ratio, 0) * phase);
    delay = ms2samp(delayMs) + ms2samp(randomMs) * abs(hold(no.noises(3 * G, G + k))) + travel
          : max(1) : min(size - 1);
    readIndex = (writeIndex - int(delay) + size) % size;
    pan = hold(no.noises(3 * G, 2 * G + k));
    window = 0.5 - 0.5 * cos(2 * ma.PI * phase);
};

// all grains of one buffer; first output is the mono sum used as feedback
grains(x) = par(k, G, grain(k, x)) :> _, _ <: (+ : *(0.5)), _, _;

// feedback loop: the grains are written back into the buffer
cloud = (+ : ma.tanh : grains) ~ *(feedback) : !, _, _ : par(c, 2, *(0.6));

process = _ <: _, _, cloud : ro.interleave(2, 2) : par(c, 2, si.interpolate(mix));
