// Multi-shape LFO
// One low-frequency phase drives seven classic LFO shapes: sine, triangle,
// ramp up, ramp down, square, sample-and-hold (a new random value each
// cycle, stepped) and smooth random (the same values glided). The selected
// shape modulates the pitch (vibrato) and the amplitude (tremolo) of a test
// tone so that it can be heard, and its value is shown on a bargraph.
//
// Signal flow: phasor -> shapes in parallel -> selector -> bargraph ->
//              (pitch modulation, amplitude modulation) of a sine tone
// Techniques: every shape computed from one phasor (ramp, abs, sin, comparison);
// ba.latch samples no.noise on each phase wrap for sample-and-hold; si.smooth
// with ba.tau2pole glides it for smooth random; ba.selectn picks the shape;
// hbargraph attached to the signal to display it.

declare name "Multi-Shape LFO";
declare description "Seven-shape LFO (sine, triangle, ramps, square, sample-and-hold, smooth random) applied to a test tone";
declare category "synthesizers/oscillators";
declare tags "lfo, modulation, sample and hold, random, vibrato, tremolo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate  = hslider("[0]Rate [unit:Hz] [scale:log]", 2, 0.05, 30, 0.01);
shape = nentry("[1]Shape [style:menu{'Sine':0;'Triangle':1;'Ramp Up':2;'Ramp Down':3;'Square':4;'Sample and Hold':5;'Smooth Random':6}]", 1, 0, 6, 1);
pitchDepth = hslider("[2]Pitch Depth [unit:semitone]", 1, 0, 12, 0.01) : si.smoo;
ampDepth   = hslider("[3]Amplitude Depth", 0.3, 0, 1, 0.01) : si.smoo;
toneFreq   = hslider("[4]Tone [unit:Hz] [scale:log]", 330, 50, 2000, 0.1) : si.smoo;
level      = hslider("[5]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

phase = (+(rate / ma.SR) : ma.frac) ~ _;
cycleStart = phase < phase';

// all shapes are bipolar, -1 .. +1
sine     = sin(2 * ma.PI * phase);
triangle = 1 - 4 * abs(phase - 0.5);
rampUp   = 2 * phase - 1;
rampDown = 1 - 2 * phase;
square   = ba.if(phase < 0.5, 1, -1);
sampleHold   = no.noise : ba.latch(cycleStart);
smoothRandom = sampleHold : si.smooth(ba.tau2pole(0.25 / rate));

lfo = ba.selectn(7, int(shape), sine, triangle, rampUp, rampDown, square, sampleHold, smoothRandom)
    : hbargraph("[6]LFO", -1, 1);

// the test tone: vibrato and tremolo from the same LFO
tone(m) = os.osc(toneFreq * 2 ^ (pitchDepth * m / 12)) * (1 - ampDepth * (0.5 + 0.5 * m));

process = lfo : tone : *(level);
