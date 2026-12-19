// Retro console echo
// The echo unit of 16-bit-era game console sound chips, as a stereo effect.
// Those chips had a small echo memory and very coarse controls, which gave
// their echoes a recognizable character:
// - the delay time moves in steps of 16 ms (1 to 15 steps);
// - the echo memory stores few bits, so each repeat adds quantization grit;
// - an 8-tap FIR filter colours the echo, chosen here among four presets
//   (flat, soft low-pass, dark, thin high-pass);
// - feedback and the left and right echo volumes are signed: a negative
//   value inverts the phase, which game composers used for wide,
//   pseudo-surround echoes.
// Each preset FIR has a gain of at most 1 at every frequency, so the loop
// stays stable for any feedback below 1.
//
// Signal flow (each channel): input -> (+ feedback) -> quantize to N bits
//   -> integer delay (steps of 16 ms) -> 8-tap FIR -> echo;
//   echo * feedback -> loop;  output = dry + echo volume * echo
// Techniques: written from primitives: the FIR is sum(i, 8, c(i) * x@i), its
// coefficients come from lists of constants read with ba.take at compile time and
// chosen at run time with ba.selectn; the delay is the @ primitive with an
// integer, bounded delay; quantization is floor based; ~ closes the loop.

declare name "Retro Console Echo";
declare description "16-bit console style stereo echo: 16 ms steps, quantized echo memory, 8-tap FIR presets, signed volumes";
declare category "effects/lo-fi";
declare tags "echo, delay, retro, console, chiptune, fir, quantization, lo-fi, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

steps    = hslider("[0]Delay [unit:x16 ms]", 6, 1, 15, 1);
feedback = hslider("[1]Feedback", 0.5, -0.95, 0.95, 0.01) : si.smoo;
filter   = nentry("[2]Filter [style:menu{'flat':0;'soft':1;'dark':2;'thin':3}]", 1, 0, 3, 1);
bits     = hslider("[3]Echo bits", 8, 4, 16, 1);
echoL    = hslider("[4]Echo left", 0.5, -1, 1, 0.01) : si.smoo;
echoR    = hslider("[5]Echo right", -0.5, -1, 1, 0.01) : si.smoo;
dry      = hslider("[6]Dry", 0.7, 0, 1, 0.01) : si.smoo;

// Delay in samples, an integer number of 16 ms steps (at most 240 ms)
delaySamples = int(steps * 0.016 * ma.SR) : min(65535);

// FIR presets: 8 coefficients each, every response bounded by 1
flat = (1,      0,     0,      0,     0,      0,     0,      0);
soft = (0.0625, 0.125, 0.1875, 0.25,  0.1875, 0.125, 0.0625, 0);
dark = (0.125,  0.125, 0.125,  0.125, 0.125,  0.125, 0.125,  0.125);
thin = (0.625,  -0.375, 0,     0,     0,      0,     0,      0);

// coefficient i of the selected preset
coef(i) = ba.take(i + 1, flat), ba.take(i + 1, soft),
          ba.take(i + 1, dark), ba.take(i + 1, thin) : ba.selectn(4, filter);

fir(x) = sum(i, 8, coef(i) * x@i);

// Quantization of the echo memory to "bits" bits over [-1, 1]
quantize(x) = floor(x * q + 0.5) / q
with {
    q = pow(2, bits - 1);
};

echo = (+ : max(-1) : min(1) : quantize : @(delaySamples) : fir) ~ *(feedback);

channel(volume, x) = dry * x + volume * echo(x);

process = channel(echoL), channel(echoR) : *(0.7), *(0.7);
