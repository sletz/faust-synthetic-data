// Two-operator FM synthesizer
// The simplest FM (frequency modulation, here implemented as phase
// modulation, as in most digital FM synthesizers) instrument: a sine
// modulator at a ratio of the note frequency shifts the phase of a sine
// carrier. The modulation index, which sets how many sidebands appear and so
// how bright the sound is, has its own envelope: the spectrum opens and
// closes during the note, the key idea of Chowning's FM synthesis (1973).
// Integer ratios give harmonic spectra, other ratios inharmonic ones.
//
// Signal flow: freq -> modulator phase -> sin * index envelope
//              -> + carrier phase -> sin -> amplitude envelope -> gain
// Techniques: phase accumulators written from primitives (~ and ma.frac);
// phase modulation sin(2*pi*phase + I*sin(2*pi*modPhase)); separate en.adsr
// for the index and the amplitude; velocity scaling of the index.

declare name "Two-Operator FM";
declare description "Two-operator phase-modulation synth with carrier and modulator ratios and an index envelope";
declare category "synthesizers/fm-and-pm";
declare tags "fm, phase modulation, operator, index envelope, chowning, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

carRatio = hslider("h:[0]Operators/[0]Carrier Ratio", 1, 0.5, 8, 0.01);
modRatio = hslider("h:[0]Operators/[1]Modulator Ratio", 2, 0.5, 16, 0.01);
index    = hslider("h:[0]Operators/[2]Index", 4, 0, 12, 0.01) : si.smoo;
velIndex = hslider("h:[0]Operators/[3]Velocity to Index", 0.5, 0, 1, 0.01);

iA = hslider("h:[1]Index Envelope/[0]Attack [unit:s]", 0.005, 0.001, 2, 0.001);
iD = hslider("h:[1]Index Envelope/[1]Decay [unit:s]", 0.6, 0.01, 4, 0.01);
iS = hslider("h:[1]Index Envelope/[2]Sustain", 0.25, 0, 1, 0.01);
aD = hslider("h:[2]Amp Envelope/[0]Decay [unit:s]", 1.5, 0.01, 6, 0.01);
aS = hslider("h:[2]Amp Envelope/[1]Sustain", 0.6, 0, 1, 0.01);
aR = hslider("h:[2]Amp Envelope/[2]Release [unit:s]", 0.4, 0.01, 4, 0.01);

phasor(f) = (+(f / ma.SR) : ma.frac) ~ _;
twoPi = 2 * ma.PI;

// index scaled down for soft notes when velocity sensitivity is high
indexEnv = en.adsr(iA, iD, iS, aR, gate) * index * (1 - velIndex + velIndex * gain);
ampEnv   = en.adsr(0.002, aD, aS, aR, gate);

modulator = sin(twoPi * phasor(freq * modRatio)) * indexEnv;
carrier   = sin(twoPi * phasor(freq * carRatio) + modulator);

process = carrier * ampEnv * gain * 0.25;
