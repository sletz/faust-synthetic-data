// Tape echo
// A delay line whose time wanders slowly (wow) and quickly (flutter), with a
// low-pass filter and a soft saturator in the feedback loop, as in a tape
// echo. Each repeat is darker and slightly more distorted than the previous
// one. The dry signal and the echoes are mixed at the output.
//
// Signal flow: input -> (+ feedback) -> modulated delay -> tone -> saturation
//              -> feedback; output = dry + mix * echoes
// Techniques: de.fdelay (fractional delay) modulated by two sine LFOs,
// fi.lowpass and ma.tanh inside the loop, the ~ operator for the feedback,
// si.smoo on the delay time so that turning the knob bends the pitch like a
// real tape machine instead of clicking.

declare name "Tape Echo";
declare description "Tape-style echo with wow, flutter and a darkening, saturating feedback loop";
declare category "effects/delays";
declare tags "delay, echo, tape, feedback, wow, flutter, saturation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

time     = hslider("[0]Time [unit:ms]", 350, 20, 1500, 1) : si.smoo;
feedback = hslider("[1]Feedback", 0.55, 0, 0.95, 0.01);
tone     = hslider("[2]Tone [unit:Hz] [scale:log]", 3500, 500, 12000, 1);
drive    = hslider("[3]Drive", 1.5, 1, 6, 0.01);
wow      = hslider("[4]Wow [unit:%]", 20, 0, 100, 1) / 100;
flutter  = hslider("[5]Flutter [unit:%]", 15, 0, 100, 1) / 100;
mix      = hslider("[6]Mix", 0.4, 0, 1, 0.01) : si.smoo;

maxDelay = 2 ^ 17; // samples, enough for 1.5 s at 48 kHz plus modulation

// delay time in samples, with a slow and a fast wobble
delaySamples = (time / 1000 + modulation) * ma.SR
with {
    modulation = wow * 0.004 * os.osc(0.6) + flutter * 0.0006 * os.osc(7.3);
};

// what happens to the signal on each trip around the loop
tapeLoop = de.fdelay(maxDelay, delaySamples)
         : fi.lowpass(2, tone)
         : saturate;

saturate(x) = ma.tanh(drive * x) / drive;

echo = (+ : tapeLoop) ~ *(feedback);

process = _ <: _, (echo : *(mix)) :> *(0.8);
