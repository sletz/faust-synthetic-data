// Ping-pong delay
// A stereo echo whose repeats bounce from one side to the other. The input is
// summed to mono and enters the left delay line; the left line feeds the right
// line, and the right line feeds back into the left one, so the echoes
// alternate left, right, left... Each trip through the right line passes a
// one-pole low-pass filter, so the bouncing echoes get darker as they fade.
//
// Signal flow: (L + R) / 2 -> (+ feedback) -> left line -> right line -> tone
//              -> * feedback -> back to the left line;
//              output L = dry L + mix * left line, R = dry R + mix * right line
// Techniques: written from the primitives: a linearly interpolated fractional
// delay built from two @ taps, a one-pole low-pass written with ~, and a
// two-output feedback loop where ~ routes only the right line back (the !
// discards the left output in the feedback path).

declare name "Ping-Pong Delay";
declare description "Stereo ping-pong echo, written from primitives, with cross-feedback and a darkening tone filter";
declare category "effects/delays";
declare tags "delay, echo, ping-pong, stereo, feedback, primitives";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

time     = hslider("[0]Time [unit:ms]", 375, 10, 1000, 1) : si.smoo;
feedback = hslider("[1]Feedback", 0.6, 0, 0.95, 0.01);
tone     = hslider("[2]Tone [unit:Hz] [scale:log]", 5000, 300, 16000, 1) : si.smoo;
mix      = hslider("[3]Mix", 0.5, 0, 1, 0.01) : si.smoo;

MAXDELAY = 65536; // samples: 1 s at 48 kHz, plus margin; the @ taps need a bound

// fractional delay of d samples: linear interpolation between two integer taps
fracDelay(d) = _ <: @(i), @(i + 1) : *(1 - f), *(f) :> _
with {
    dc = min(MAXDELAY - 2, max(0, d)); // keep the taps inside the buffer
    i  = int(dc);
    f  = dc - i;
};

// one-pole low-pass y = (1 - p) x + p y[n-1], p from the cutoff frequency
onePoleLP(fc) = *(1 - p) : + ~ *(p)
with {
    p = exp(-2 * ma.PI * fc / ma.SR);
};

delaySamples = time * ma.SR / 1000;

leftLine  = fracDelay(delaySamples);
rightLine = fracDelay(delaySamples) : onePoleLP(tone);

// one input (the mono signal), two outputs (the left and right echoes);
// only the right echo goes back, scaled by the feedback gain
bounce(x) = (+(x) : leftLine <: _, rightLine) ~ (!, *(feedback));

process(l, r) = bounce((l + r) / 2) : *(mix), *(mix) : +(l), +(r) : *(0.7), *(0.7);
