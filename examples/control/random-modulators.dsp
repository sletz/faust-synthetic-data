// Random modulation sources (four control outputs)
// A module of four random control signals, output at audio rate so that
// they can drive other programs, analog gear through DC-coupled outputs or
// a modular system, as on random-voltage Eurorack modules:
//   1. smooth random: random values at a given rate, joined by a low-pass,
//      a slowly wandering curve;
//   2. stepped random: a new value at each clock tick, held until the next
//      one (sample and hold of white noise);
//   3. random walk: each sample adds a small random step to the previous
//      value (Brownian motion), folded back into [-1, 1] at the edges;
//   4. random gate: at each tick the gate opens for half a period with a
//      given probability (a Bernoulli trial), for generative rhythms.
// The four noise sources are decorrelated, and every output is in [-1, 1]
// (the gate in [0, 1]) times the output level.
//
// Signal flow: clock and noises -> 4 generators -> 4 outputs
// Techniques: no.noises for decorrelated noises, latched noise and a chain
// of fi.lowpass for the smooth curve, ba.latch for sample and hold, a
// random walk written with ~ and a folding function, a probability test
// against a uniform random number, one bargraph per output.

declare name "Random Modulators";
declare description "Four random control sources: smooth random, stepped random, random walk and probability gate";
declare category "control";
declare tags "random, modulation, sample and hold, random walk, brownian, probability, cv";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate        = hslider("[0]Clock rate [unit:Hz]", 4, 0.1, 30, 0.01);
smoothRate  = hslider("[1]Smooth rate [unit:Hz]", 1.5, 0.05, 20, 0.01);
walkSpeed   = hslider("[2]Walk speed", 0.3, 0, 1, 0.01);
probability = hslider("[3]Gate probability [unit:%]", 50, 0, 100, 1) / 100;
level       = hslider("[4]Output level", 0.8, 0, 1, 0.01) : si.smoo;

noise(i) = no.noises(4, i);           // four decorrelated white noises

phase = os.lf_sawpos(rate);
tick  = (phase < phase') | (1 - 1');  // wrap of the ramp, and the first sample

// 1. smooth random: a value held for 1/smoothRate s, then three one-pole
// low-passes at the same rate (no overshoot, so it stays in [-1, 1]).
// no.lfnoise does the same, but it is clocked by a rotation oscillator that
// the compiler certifies only for 30 s in single precision; a phase ramp
// does not drift.
smoothPhase  = os.lf_sawpos(smoothRate);
smoothRandom = noise(0) : ba.latch((smoothPhase < smoothPhase') | (1 - 1'))
             : seq(i, 3, fi.lowpass(1, smoothRate));

// 2. stepped random
steppedRandom = noise(1) : ba.latch(tick);

// 3. random walk folded into [-1, 1]
fold(x) = select2(x > 1, select2(x < -1, x, -2 - x), 2 - x);
stepSize = walkSpeed * walkSpeed * 0.01;     // per sample, about 0.003 at the default
randomWalk = (+(noise(2) * stepSize) : fold) ~ _;

// 4. random gate: the coin is tossed at each tick
coin = (noise(3) + 1) / 2 : ba.latch(tick);
randomGate = (coin < probability) * (phase < 0.5);

show(i) = vbargraph("Out %i", -1, 1);

process = smoothRandom, steppedRandom, randomWalk, randomGate
        : par(i, 4, *(level) : show(i + 1));
