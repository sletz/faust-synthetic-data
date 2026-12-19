// Band-limited oscillator with a shape selector
// The classic waveforms of an analog synthesizer, taken from the oscillators
// library, which already suppresses their aliasing: sine, triangle, sawtooth,
// square and a pulse wave with a variable duty cycle. A shape menu chooses
// one, with a short crossfade so that switching does not click. A vibrato LFO
// and a fine tune control the pitch.
//
// Signal flow: frequency (+ fine tune, + vibrato) -> five oscillators in
//              parallel -> crossfading selector -> level
// Techniques: os.osc, os.triangle, os.sawtooth, os.square, os.pulsetrain
// (alias-suppressed by differentiated polynomial waves), ba.selectmulti to
// crossfade between circuits, os.lf_triangle as a vibrato LFO, cents to
// frequency ratio with 2^(c/1200).

declare name "Band-Limited Shapes";
declare description "Alias-suppressed sine, triangle, saw, square and pulse oscillators with a click-free shape selector";
declare category "synthesizers/oscillators";
declare tags "oscillator, band-limited, waveform, pulse width, vibrato, selector";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

freq   = hslider("[0]Frequency [unit:Hz] [scale:log]", 110, 20, 5000, 0.01) : si.smoo;
fine   = hslider("[1]Fine [unit:cent]", 0, -100, 100, 1) : si.smoo;
shape  = nentry("[2]Shape [style:menu{'Sine':0;'Triangle':1;'Sawtooth':2;'Square':3;'Pulse':4}]", 2, 0, 4, 1);
duty   = hslider("[3]Pulse Width [unit:%]", 25, 5, 95, 1) / 100 : si.smoo;
vibDepth = hslider("[4]Vibrato Depth [unit:cent]", 0, 0, 100, 1) : si.smoo;
vibRate  = hslider("[5]Vibrato Rate [unit:Hz]", 5, 0.1, 12, 0.01);
level  = hslider("[6]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

cents2ratio(c) = 2 ^ (c / 1200);

// pitch after fine tuning and vibrato
pitch = freq * cents2ratio(fine + vibDepth * os.lf_triangle(vibRate));

shapes = (os.osc(pitch),
          os.triangle(pitch),
          os.sawtooth(pitch),
          os.square(pitch),
          os.pulsetrain(pitch, duty));

// 10 ms crossfade between the old and the new shape
process = ba.selectmulti(int(ma.SR / 100), shapes, int(shape)) * level;
