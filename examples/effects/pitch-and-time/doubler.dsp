// Automatic double tracker
// Imitates a part played or sung twice: two copies of the mono input, each
// delayed by 10 to 40 ms, with a delay that drifts at random so that their
// timing and pitch wander slightly like a second take. The copies are panned
// left and right around the dry signal, which stays in the centre. The input
// is mono and the output stereo (1 -> 2): creating the stereo image is the
// point of the effect.
//
// Signal flow: input -> centre (dry)
//              input -> 2 x [random-drift delay -> tone -> level] -> pan L/R
// Techniques: no.multinoise for two decorrelated random sources, a 2nd-order
// fi.lowpass at a few Hz turning noise into a slow drift, de.fdelay for
// smooth fractional delays (the drift bends the pitch by a few cents),
// fi.lowpass to soften the copies, equal-power panning with a stereo spread
// control, :> to sum the three stereo pairs.

declare name "Doubler";
declare description "Automatic double tracking: two randomly drifting delayed copies panned around the dry signal";
declare category "effects/pitch-and-time";
declare tags "doubler, double tracking, adt, delay, stereo, drift";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

baseMs  = hslider("[0]Delay [unit:ms]", 22, 10, 40, 0.1) : si.smoo;
drift   = hslider("[1]Drift [unit:ms]", 3, 0, 8, 0.1) : si.smoo;
rate    = hslider("[2]Drift rate [unit:Hz]", 1.5, 0.1, 6, 0.01);
tone    = hslider("[3]Tone [unit:Hz] [scale:log]", 7000, 1000, 16000, 1);
spread  = hslider("[4]Spread", 0.8, 0, 1, 0.01) : si.smoo;
copies  = hslider("[5]Copies level [unit:dB]", -4, -40, 0, 0.1) : ba.db2linear : si.smoo;
dry     = hslider("[6]Dry level [unit:dB]", -3, -40, 0, 0.1) : ba.db2linear : si.smoo;

maxDelay = 4096; // samples, more than 48 ms at 48 kHz + drift

// A slow random signal in about [-1, 1]: white noise through a very low
// low-pass, scaled up because the filter keeps only a small part of it.
wander(i) = no.multinoise(2) : ba.selector(i, 2) : fi.lowpass(2, rate) : *(gainUp) : max(-1) : min(1)
with {
    gainUp = 0.55 * sqrt(ma.SR / rate); // gives an rms near 0.4
};

copy(i) = de.fdelay(maxDelay, delaySamples) : fi.lowpass(1, tone) : *(copies)
with {
    // the two copies sit a few ms apart so they do not fuse
    offset = 0.35 * i * baseMs;
    delaySamples = (baseMs + offset + drift * wander(i)) * 0.001 * ma.SR;
};

// pan a signal to p in [-1, 1] with an equal-power law
pan(p) = _ <: *(cos(a)), *(sin(a)) with { a = (p + 1) * ma.PI / 4; };

process = _ <: (*(dry) <: _, _ : *(0.7071), *(0.7071)),
               (copy(0) : pan(0 - spread)),
               (copy(1) : pan(spread))
          :> _, _;
