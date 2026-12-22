// Integer LCG noise
// The noise of early digital synthesizers and sound chips: a linear
// congruential generator, x <- (a * x + c) mod 2^31 with the constants of the
// C library's rand() (a = 1103515245, c = 12345), stepped at a rate of its
// own and held between steps, one bit of the state giving the output (+1 or
// -1). Faust's int is 32 bits and its product wraps modulo 2^32, so `& 2^31-1`
// is the modulo. The generator starts from 0, a state like any other.
//
// The bit read decides the sound. Bit k of an LCG modulo a power of two
// repeats every 2^(k+1) steps: the low bits are short loops, heard as a
// pitch (bit 0 alternates, a square wave at half the step rate), and the
// high bits are long, heard as noise. A step rate that follows the note
// turns the short loops into buzzy, metallic tones and the long ones into
// pitched noise, as on the noise channels of game consoles.
//
// Signal flow: phasor at the step rate -> step pulse -> LCG (int recursion,
//              held between pulses) -> bit k -> +1/-1 -> gain
// Techniques: integer arithmetic (*, +, &, >>) in a recursion, a phasor and
// its wrap as a clock, sample and hold with ba.if, an int recursion started
// from 0.

declare name "Integer LCG Noise";
declare description "Linear congruential noise in integer arithmetic, clocked and held, one bit of the state as output: from tones to noise";
declare category "synthesizers/oscillators";
declare tags "noise, lcg, random, integer, bit, chip, lo-fi, sample and hold";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate = hslider("[1]Step rate [unit:Hz][scale:log][tooltip:how many times a second the generator steps]",
               5000, 20, 48000, 1);
bit = nentry("[2]Bit [tooltip:the bit of the state heard: 0 to 4 are tones, 12 and up are noise]",
             16, 0, 30, 1);
level = hslider("[3]Level [unit:dB]", -18, -60, 0, 0.1) : ba.db2linear : si.smoo;

// one step of the generator, on 31 bits
step(x) = (x * 1103515245 + 12345) & 2147483647;

// a pulse each time the phasor at the step rate wraps: tested on the sum
// before ma.frac, since at the sample rate (an increment of 1) the phase
// itself never moves
clock = ph' + inc >= 1.0
with {
    inc = min(rate, ma.SR) / ma.SR;
    ph = (+(inc) : ma.frac) ~ _;
};

// the state, stepped on each pulse and held between them
lcg = loop ~ _
with {
    loop(x) = ba.if(clock, step(x), x);
};

// bit k of the state as +1 or -1
heard = ((lcg >> int(bit)) & 1) * 2 - 1;

process = heard * level;
