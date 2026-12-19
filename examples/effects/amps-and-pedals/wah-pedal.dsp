// Wah pedal with LFO mode
// A wah pedal is a resonant band-pass filter whose center frequency follows
// the position of a foot rocker: heel down sounds dark ("oo"), toe down
// bright ("ee"), and rocking it makes the guitar "talk". This example uses
// the digitized wah circuit of the Faust libraries (ve.crybaby), which also
// raises the gain as the pedal goes toward the toe, like the original.
//
// The pedal can be moved by hand, or by an LFO for a rhythmic wah when no
// expression pedal is available. A Taper control bends the travel of the
// pedal (a real rocker is not linear): below 1 more of the travel is spent in
// the bright part, above 1 in the dark part. The pedal position is smoothed,
// so that a MIDI expression pedal with coarse steps does not crackle.
// The resonance is strong: a pure tone at the peak comes out more than 20 dB
// louder, so the level starts at -20 dB.
//
// Signal flow: (pedal | LFO) -> taper -> smoothing -> wah amount
//              input -> ve.crybaby(wah amount) -> level
// Techniques: ve.crybaby (pedal position in [0, 1]), os.osc for the LFO,
// select2 between manual and LFO, pow for the taper, si.smooth with
// ba.tau2pole for a slower, adjustable smoothing.

declare name "Wah Pedal";
declare description "Wah pedal with manual or LFO-driven sweep, pedal taper and smoothing";
declare category "effects/amps-and-pedals";
declare tags "wah, pedal, guitar, band-pass, lfo, expression";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

pedal   = hslider("[0]Pedal [midi:ctrl 11]", 0.5, 0, 1, 0.001);
useLfo  = checkbox("[1]LFO");
rate    = hslider("[2]LFO rate [unit:Hz]", 2, 0.1, 8, 0.01);
depth   = hslider("[3]LFO depth", 0.8, 0, 1, 0.01);
taper   = hslider("[4]Taper", 1, 0.3, 3, 0.01);
glide   = hslider("[5]Glide [unit:ms]", 20, 1, 200, 1);
level   = hslider("[6]Level [unit:dB]", -20, -40, 0, 0.1) : ba.db2linear : si.smoo;

// LFO swinging around the middle of the pedal travel
lfo = 0.5 + 0.5 * depth * os.osc(rate);

position = select2(useLfo, pedal, lfo)
         : pow(_, taper)
         : si.smooth(ba.tau2pole(glide / 1000));

process = ve.crybaby(position) : *(level);
