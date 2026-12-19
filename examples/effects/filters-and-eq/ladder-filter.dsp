// Four-pole ladder filter
// A transistor-ladder style low-pass in the spirit of the classic Moog
// filter: four identical one-pole low-pass stages in series and a global
// negative feedback from the last stage to the input. Turning the feedback
// up makes the filter resonate at the cutoff and, at the top of the range,
// self-oscillate. A tanh saturator at the input of the ladder keeps the
// loop bounded and adds the warm compression of the analog circuit.
//
// Signal flow: input * drive -> (- k * ladder output) -> tanh
//              -> 4 x one-pole low-pass -> output (fed back)
// Techniques: a zero-delay-feedback ladder after Zavalishin ("The Art of VA
// Filter Design"): each stage is a trapezoidal one-pole y = G x + (1 - G) s,
// so the output of the chain is G^4 u + S, and the feedback loop is solved
// for the current sample (u = x - k y4) before the saturator is applied.
// The four stage states come back through ~ (_,_,_,_). A bass compensation
// gain (1 + comp * k) offsets the loss of low end that resonance causes.
// The cutoff is the frequency of the stage poles: with no resonance the
// four stages are 12 dB down there.

declare name "Four-Pole Ladder Filter";
declare description "Moog-style 24 dB/octave resonant ladder low-pass with zero-delay feedback, input saturation and bass compensation";
declare category "effects/filters-and-eq";
declare tags "filter, ladder, moog, lowpass, resonance, zero-delay-feedback, saturation, virtual-analog";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

cutoff = hslider("[0]Cutoff [unit:Hz] [scale:log]", 1200, 30, 16000, 0.1) : si.smoo;
reso   = hslider("[1]Resonance", 0.5, 0, 1.05, 0.001) : si.smoo;
drive  = hslider("[2]Drive [unit:dB]", 0, -12, 24, 0.1) : ba.db2linear : si.smoo;
comp   = hslider("[3]Bass compensation", 0.5, 0, 1, 0.01) : si.smoo;
level  = hslider("[4]Output [unit:dB]", -6, -24, 6, 0.1) : ba.db2linear : si.smoo;

k = 4 * reso;                                           // the ladder rings forever at k = 4
g = tan(ma.PI * min(cutoff, 0.45 * ma.SR) / ma.SR);     // prewarped stage gain
G = g / (1 + g);                                        // trapezoidal one-pole gain

// one trapezoidal one-pole stage: output and new state from input and state
stage(x, s) = y, y + v
with {
    v = (x - s) * G;
    y = v + s;
};

// One sample of the ladder. s1..s4 are the stage states of the previous
// sample; it returns the four new states (they go back through ~), then
// the output of the last stage.
ladderTick(s1, s2, s3, s4, x) = n1, n2, n3, n4, y4
with {
    input = drive * x * (1 + comp * k);
    // what the chain adds from its states alone, then the loop solved linearly
    S     = (1 - G) * (G * G * G * s1 + G * G * s2 + G * s3 + s4);
    y4lin = (G * G * G * G * input + S) / (1 + k * G * G * G * G);
    u     = ma.tanh(input - k * y4lin);   // saturated ladder input
    // run the four stages with that input
    y1 = stage(u, s1) : _, !;   n1 = stage(u, s1) : !, _;
    y2 = stage(y1, s2) : _, !;  n2 = stage(y1, s2) : !, _;
    y3 = stage(y2, s3) : _, !;  n3 = stage(y2, s3) : !, _;
    y4 = stage(y3, s4) : _, !;  n4 = stage(y3, s4) : !, _;
};

ladder = ladderTick ~ (_, _, _, _) : !, !, !, !, _;

// the driven input is louder: scale back by the square root of the drive
process = ladder : /(sqrt(drive)) : *(level);
