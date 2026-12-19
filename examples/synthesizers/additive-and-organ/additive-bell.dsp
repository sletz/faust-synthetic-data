// Additive bell
// A bell built partial by partial, after the bell of Jean-Claude Risset's
// catalogue of computer-synthesized sounds (1969): eleven sine partials at
// inharmonic ratios of the played frequency, some of them in close pairs a
// fraction of a hertz to a few hertz apart, which beat slowly. Each partial
// has its own amplitude and its own decay time, longest for the lowest
// partial ("hum") and shortest for the highest, so that the timbre changes
// as the bell rings.
//
// Signal flow: key press -> 11 exponential decay envelopes (one per partial)
//              * sines at ratio * freq (+ beat offset in Hz) -> sum -> gain
// Techniques: four parallel lists (ratios, offsets, amplitudes, durations)
// read by ba.take inside par(i, 11, ...); exponential decay written from
// primitives: a one-pole recursion with ~ reset to 1 by the rising edge of
// the gate, followed by a 1 ms smoothing; the decay pole from ba.tau2pole.

declare name "Additive Bell";
declare description "Risset-style inharmonic additive bell: eleven partials with beating pairs and individual decays";
declare category "synthesizers/additive-and-organ";
declare tags "additive, bell, inharmonic, risset, partials, decay, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 440, 20, 3000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

duration = hslider("[0]Duration [unit:s]", 8, 0.5, 30, 0.1);
beat     = hslider("[1]Beating", 1, 0, 3, 0.01) : si.smoo;
bright   = hslider("[2]Brightness", 1, 0, 2, 0.01) : si.smoo;

// the partials: frequency ratio, offset in Hz, relative amplitude and
// relative duration
ratios    = (0.56, 0.56, 0.92, 0.92, 1.19, 1.7, 2, 2.74, 3, 3.76, 4.07);
offsets   = (0, 1, 0, 1.7, 0, 0, 0, 0, 0, 0, 0);
amps      = (1, 0.67, 1, 1.8, 2.67, 1.67, 1.46, 1.33, 1.33, 1, 1.33);
durations = (1, 0.9, 0.65, 0.55, 0.325, 0.35, 0.25, 0.2, 0.15, 0.1, 0.075);
N = 11;

strike = gate > gate';   // 1 on the sample where the key goes down

// exponential decay, restarted at 1 on each strike; t60 in seconds
decayEnv(t60) = loop ~ _ : si.smooth(ba.tau2pole(0.001))
with {
    p = ba.tau2pole(t60 / 6.91);
    loop(prev) = select2(strike, prev * p, 1);
};

partial(i) = os.osc(freq * ba.take(i + 1, ratios) + beat * ba.take(i + 1, offsets))
           * ba.take(i + 1, amps) * tiltGain
           * decayEnv(duration * ba.take(i + 1, durations))
with { tiltGain = ba.take(i + 1, ratios) ^ (bright - 1); };

process = par(i, N, partial(i)) :> *(gain * 0.035);
