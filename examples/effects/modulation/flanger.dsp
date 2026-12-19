// Flanger with through-zero mode
// A flanger mixes a signal with a copy delayed by a few milliseconds whose
// delay sweeps up and down: the sum is a comb filter whose notches glide,
// the "jet plane" sound. Feedback from the delayed copy deepens the notches
// into resonant peaks (negative feedback gives hollower peaks). In the
// through-zero mode, the dry path is itself delayed by the middle of the
// sweep, so the moving copy passes in front of and behind the dry one, as
// when two tape machines were flanged by hand: at the crossing the two cancel
// and the sweep "goes through zero".
//
// Signal flow: input -> (+ feedback) -> swept delay -> wet
//              input -> fixed delay (through-zero only) -> dry
//              output = (dry + depth-mixed wet) / 2
// Techniques: an LFO written from the primitives (phase accumulator with ~
// and ma.frac, folded into a triangle), de.fdelay for the swept and the
// fixed delays, select2 to choose the mode, the ~ operator for the feedback.

declare name "Through-Zero Flanger";
declare description "Flanger with feedback and a through-zero mode where the swept copy crosses the dry signal";
declare category "effects/modulation";
declare tags "flanger, through-zero, comb filter, lfo, feedback, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate        = hslider("[0]Rate [unit:Hz]", 0.25, 0.02, 5, 0.01);
sweep       = hslider("[1]Sweep [unit:ms]", 4, 0.1, 10, 0.01) : si.smoo;
manual      = hslider("[2]Manual [unit:ms]", 0.5, 0.05, 5, 0.01) : si.smoo;
feedback    = hslider("[3]Feedback", 0.5, -0.9, 0.9, 0.01) : si.smoo;
depth       = hslider("[4]Depth", 1, 0, 1, 0.01) : si.smoo;
throughZero = checkbox("[5]Through Zero");

MAXDELAY = 2 ^ 12; // samples: 15.05 ms at 192 kHz is 2890

ms2samp(ms) = ms * ma.SR / 1000;

// LFO from the primitives: a phase ramp 0..1, folded into a triangle 0..1
phasor(f) = (+(f / ma.SR) : ma.frac) ~ _;
triangle(f) = 1 - abs(2 * phasor(f) - 1);

// sweep range: classic from `manual` up; through-zero centred on `center`
center = manual + sweep / 2;           // the delay of the dry path in TZ mode
wetDelay = manual + sweep * triangle(rate);
dryDelay = select2(throughZero, 0, center) : si.smoo;

// the wet path, with feedback around the swept delay
wet = (+ : de.fdelay(MAXDELAY, ms2samp(wetDelay))) ~ *(feedback);

// the feedback loop peaks at 1 / (1 - |feedback|): this gain brings the
// resonant peaks of the wet path back to unity
wetGain = 1 - abs(feedback);

process = _ <: de.fdelay(MAXDELAY, ms2samp(dryDelay)), (wet : *(depth * wetGain))
        :> *(0.5);
