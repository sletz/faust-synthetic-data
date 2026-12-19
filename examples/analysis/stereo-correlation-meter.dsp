// Stereo correlation and balance meter
// The phase-correlation meter of mastering consoles, with a balance and a
// width readout. Correlation is the normalized average of L x R: +1 for a
// mono signal, 0 for unrelated channels, -1 when one channel is the
// inverse of the other (a mono fold-down would cancel). Balance is the
// level difference between the channels in dB, width the level of the side
// signal relative to the mid signal. All averages use the same time
// constant. The audio passes through unchanged (2 -> 2).
//
// Signal flow: L, R -> products L*R, L^2, R^2 and (M, S) powers
//              -> one-pole averages -> ratios -> bargraphs
// Techniques: written from the primitives: a one-pole low-pass for the
// averages (+ ~ *(pole)), the correlation formula
// <LR> / sqrt(<L^2><R^2>) with a guard against silence, mid/side powers,
// dB ratios with 10*log10, attach to keep the audio untouched.

declare name "Stereo Correlation Meter";
declare description "Pass-through phase correlation, balance and stereo width meter";
declare category "analysis";
declare tags "correlation, phase, stereo, balance, width, mid side, meter";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

averaging = hslider("[0]Averaging [unit:ms]", 300, 20, 3000, 1) / 1000;

// one-pole running average with time constant `averaging`
pole = exp(-1 / (averaging * ma.SR));
average = *(1 - pole) : + ~ *(pole);

tiny = 1e-12; // keeps the ratios defined in silence

correlation(l, r) = average(l * r) / sqrt(average(l * l) * average(r * r) + tiny);

balanceDb(l, r) = 10 * log10((average(r * r) + tiny) / (average(l * l) + tiny))
                : max(-24) : min(24);

widthDb(l, r) = 10 * log10((average(s * s) + tiny) / (average(m * m) + tiny))
              : max(-40) : min(20)
with {
    m = (l + r) / 2;
    s = (l - r) / 2;
};

meters(l, r) = (correlation(l, r) : hbargraph("[1]Correlation", -1, 1)),
               (balanceDb(l, r)   : hbargraph("[2]Balance [unit:dB] [tooltip:right level minus left level]", -24, 24)),
               (widthDb(l, r)     : hbargraph("[3]Width [unit:dB] [tooltip:side level relative to mid level]", -40, 20));

process(l, r) = (l : attach(_, meters(l, r) :> _)), r;
