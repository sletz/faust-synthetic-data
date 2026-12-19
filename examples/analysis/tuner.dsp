// Zero-crossing tuner
// A monophonic pitch detector and tuner display. The input is band-limited
// to keep mostly its fundamental, then a comparator with hysteresis (a
// Schmitt trigger, whose thresholds follow the signal level) turns it into
// a square wave that changes state once per period. The time between two
// rising edges is the period; it is averaged over a few periods and turned
// into a frequency, a MIDI note and a deviation in cents from the nearest
// equal-tempered note (reference A4 adjustable). For comparison the
// library's adaptive zero-crossing tracker (an.pitchTracker) is shown too.
// The display freezes when the input is too quiet. Audio passes (1 -> 1).
//
// Signal flow: input -> high-pass 50 Hz -> low-pass -> Schmitt trigger
//              -> rising edges -> samples between edges -> average
//              -> Hz, note, cents -> bargraphs
// Techniques: fi.highpass and fi.lowpass to isolate the fundamental, a
// hysteresis comparator written with ~ and select2, an edge counter that
// resets itself (~), sub-sample edge times by linear interpolation, ba.sAndH
// to hold the last period, a smoothing applied only on new measurements,
// ba.hz2midikey and rint for the note and cents.

declare name "Tuner";
declare description "Zero-crossing pitch detector with hysteresis: frequency, note and cents bargraphs";
declare category "analysis";
declare tags "tuner, pitch detection, zero crossing, schmitt trigger, frequency, cents";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

reference = hslider("[0]A4 reference [unit:Hz]", 440, 415, 466, 0.1);
maxFreq   = hslider("[1]Highest note [unit:Hz] [scale:log]", 1000, 200, 2000, 1);
gateDb    = hslider("[2]Gate [unit:dB]", -50, -80, -20, 0.1);

// keep the fundamental: rumble out, harmonics strongly reduced
conditioned = fi.highpass(2, 50) : fi.lowpass(4, maxFreq);

level = an.amp_follower_ar(0.001, 0.05);

// threshold of the Schmitt trigger: 30 % of the current level
threshold(x) = 0.3 * level(x);

// Schmitt trigger: goes high above +h, low below -h, keeps its state between
schmitt(x) = state ~ _
with {
    h = threshold(x);
    state(prev) = select2(prev, x > h, x > 0 - h);
};

// Period in samples, measured between two rising edges of the trigger.
// The counter is 0 on an edge, so count' + 1 is the whole number of samples
// between edges; each edge is then placed between two samples by linear
// interpolation (where x actually crossed +h), which removes the jitter of
// a whole-sample measure at high pitches.
period(x) = (count' + 1 - offset + offset@1 : ba.sAndH(rising)), rising
with {
    sq = schmitt(x);
    rising = sq > sq';
    count = (+(1) : *(1 - rising)) ~ _;
    // fraction of a sample since the crossing, held until the next edge
    crossing = (x - threshold(x)) / max(1e-9, x - x') : max(0) : min(1);
    offset = crossing : ba.sAndH(rising);
};

// a running average over about four periods, updated only on an edge
averaged(p, rising) = p : (smooth ~ _)
with {
    smooth(prev, new) = select2(rising, prev, prev + 0.25 * (new - prev));
};

audible(x) = (x : level : ba.linear2db) > gateDb;

frequency(x) = ma.SR / max(1, x : conditioned : period : averaged)
             : ba.sAndH(audible(x));

note(f)  = ba.hz2midikey(f) + 12 * ma.log2(440 / reference);
cents(f) = 100 * (note(f) - rint(note(f)));

displays(x) = (f : hbargraph("[3]Frequency [unit:Hz]", 0, 2000)),
              (rint(note(f)) : hbargraph("[4]Note [unit:MIDI]", 0, 127)),
              (cents(f) : hbargraph("[5]Cents", -50, 50)),
              (x : an.pitchTracker(4, 0.05) : hbargraph("[6]Library estimate [unit:Hz]", 0, 2000))
            :> _
with {
    f = frequency(x);
};

process = _ <: attach(_, displays);
