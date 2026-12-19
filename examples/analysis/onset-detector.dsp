// Onset detector
// Finds the starts of notes and hits in real time. The input is
// high-passed (attacks carry most of their energy high), and two envelope
// followers track it: a fast one and a slow one. When the fast envelope
// jumps above the slow one by more than Sensitivity dB, above a level floor,
// and at least Min interval after the previous onset, an onset is reported.
// Output 1 is the input unchanged; output 2 is a trigger signal, a short
// pulse of 1 at each onset (1 -> 2), usable to drive an envelope, a sampler
// or a counter. Bargraphs show the detection function and an onset count.
//
// Signal flow: input -> high-pass -> fast and slow envelopes (dB)
//              -> difference -> threshold + floor + refractory timer
//              -> pulse output, counter bargraph
// Techniques: fi.highpass, two an.amp_follower_ar with different times,
// ba.linear2db, a refractory timer written with ~ that both counts and
// blocks, ba.impulsify on the detector's rising edge, a pulse stretched
// with a countdown, a modulo counter for the display.

declare name "Onset Detector";
declare description "Fast/slow envelope onset detector with refractory time, outputting audio and a trigger signal";
declare category "analysis";
declare tags "onset detection, transient, trigger, envelope, beat, analysis";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

sensitivity = hslider("[0]Sensitivity [unit:dB]", 6, 3, 30, 0.1);
floorDb     = hslider("[1]Floor [unit:dB]", -45, -80, -10, 0.1);
minGapMs    = hslider("[2]Min interval [unit:ms]", 60, 10, 500, 1);
emphasis    = hslider("[3]High-pass [unit:Hz] [scale:log]", 300, 20, 4000, 1);

toDb = max(1e-10) : ba.linear2db;

fastDb = an.amp_follower_ar(0.0005, 0.010) : toDb;
slowDb = an.amp_follower_ar(0.030, 0.150) : toDb;

// detection function: how far the fast envelope is above the slow one
detection = fi.highpass(2, emphasis) <: (fastDb - slowDb), fastDb;

// candidate onsets: the detection crosses the threshold while loud enough
candidate(d, lvl) = (d > sensitivity) & (lvl > floorDb) : ba.impulsify;

// refractory timer: samples since the last accepted onset; a candidate is
// accepted only when the timer has run past the minimum interval
accept(c) = (step ~ _) : !, _
with {
    gap = minGapMs * 0.001 * ma.SR;
    step(timer) = ba.if(accepted, 0, timer + 1), accepted
    with {
        accepted = c * (timer >= gap);
    };
};

// a pulse of 1 that lasts 2 ms, easier to see and to use than one sample
stretch(trig) = (max(trig * len) ~ (-(1) : max(0))) : >(0)
with {
    len = int(0.002 * ma.SR);
};

// number of onsets so far, shown modulo 1000
counter(trig) = (+(trig) : %(1000)) ~ _;

onsets = detection : (_ <: attach(_, hbargraph("[4]Detection [unit:dB]", 0, 40))), _
       : candidate : accept;

process = _ <: _, (onsets <: attach(stretch, counter : hbargraph("[5]Onsets", 0, 1000)));
