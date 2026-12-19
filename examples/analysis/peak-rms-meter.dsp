// Stereo peak and RMS meter with peak hold
// A studio level meter: for each channel it shows the sample peak with a
// fast attack and a fall of a fixed number of dB per second (as in IEC
// peak programme meters), the RMS level averaged over 300 ms, and a peak
// hold that keeps the highest value for a few seconds before falling. A clip
// light stays on for a second after any sample reaches 0 dBFS. The audio
// passes through unchanged (2 -> 2).
//
// Signal flow: x -> |x| -> peak with linear-in-dB fall -> bargraph
//              x -> x^2 -> one-pole mean -> sqrt -> bargraph
//              |x| -> hold-and-fall state machine -> bargraph
// Techniques: attach to show a meter without changing the signal,
// recursions written with ~ (a max with a decaying feedback, a two-state
// hold counter), ba.if, ba.tau2pole for the RMS time constant,
// ba.linear2db with a floor, hbargraph inside an hgroup per channel.

declare name "Peak and RMS Meter";
declare description "Stereo pass-through meter: peak with dB-per-second fall, 300 ms RMS, peak hold and clip light";
declare category "analysis";
declare tags "meter, peak, rms, peak hold, clip, bargraph, level";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

fallRate = hslider("[0]Fall rate [unit:dB/s]", 12, 3, 40, 0.1);
holdTime = hslider("[1]Hold time [unit:s]", 2, 0.5, 10, 0.1);

floorDb = -70;
toDb(x) = max(floorDb, ba.linear2db(max(x, 1e-10)));

// per-sample gain that makes a value fall by fallRate dB every second
fallCoef = ba.db2linear(0 - fallRate / ma.SR);

// peak: jumps up at once, falls at a constant dB rate
peak = abs : max ~ *(fallCoef);

// rms over about 300 ms
rms = ^(2) : si.smooth(ba.tau2pole(0.3)) : sqrt;

// peak hold: (value, age in samples). A new maximum resets the age; when
// the age exceeds the hold time the value falls like the peak meter.
peakHold = abs : (step ~ (_, _)) : _, !
with {
    step(held, age, x) = ba.if(newMax, x, ba.if(expired, held * fallCoef, held)),
                         ba.if(newMax, 0, age + 1)
    with {
        newMax  = x >= held;
        expired = age > holdTime * ma.SR;
    };
};

// clip light: 1 for one second after a sample at or above 0 dBFS
clip = abs : >=(1) : (max ~ (-(1 / ma.SR) : max(0))) : >(0);

// one column of meters per channel
column(0, x) = hgroup("[2]Meters", vgroup("[0]Left", x));
column(1, x) = hgroup("[2]Meters", vgroup("[1]Right", x));

channelMeter(c) = _ <: attach(_, displays)
with {
    g(x) = column(c, x);
    displays = _ <: (peak : toDb : g(hbargraph("[0]Peak [unit:dB]", -70, 6))),
                    (rms : toDb : g(hbargraph("[1]RMS [unit:dB]", -70, 6))),
                    (peakHold : toDb : g(hbargraph("[2]Hold [unit:dB]", -70, 6))),
                    (clip : g(hbargraph("[3]Clip", 0, 1)))
                 :> _;
};

process = channelMeter(0), channelMeter(1);
