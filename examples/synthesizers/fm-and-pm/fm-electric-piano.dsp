// FM electric piano
// The tine electric piano of 1980s FM synthesizers, rebuilt from two
// operator pairs. The body is a carrier modulated at the same frequency
// with a small, slowly decaying index: a warm tone with a few harmonics. The
// tine is a second carrier modulated at 14 times the pitch with a fast
// decaying index: the metallic "ding" at the start of each note. Harder
// keystrokes raise both indices, so loud notes bark. Higher notes decay
// faster, like real tines. A stereo tremolo (auto-pan), declared as the
// effect of the instrument, finishes the sound.
//
// Signal flow: voice: body pair (1:1) + tine pair (1:14) -> exponential
//              decay -> gain; effect: auto-pan between left and right
// Techniques: phase modulation from primitives (sin of phase + modulator);
// en.adsre exponential envelopes; velocity to modulation index; key scaling
// of the decay time; the `effect` of a polyphonic instrument with a sine LFO
// panning the mono voice sum.

declare name "FM Electric Piano";
declare description "Two-pair FM tine electric piano with velocity-sensitive bark, key-scaled decay and auto-pan effect";
declare category "synthesizers/fm-and-pm";
declare tags "fm, electric piano, tine, velocity, tremolo, auto-pan, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 261.63, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

bodyIndex = hslider("h:[0]Piano/[0]Body Index", 1.2, 0, 4, 0.01) : si.smoo;
tineIndex = hslider("h:[0]Piano/[1]Tine Index", 2.5, 0, 8, 0.01) : si.smoo;
tineLevel = hslider("h:[0]Piano/[2]Tine Level", 0.25, 0, 1, 0.01) : si.smoo;
decay     = hslider("h:[0]Piano/[3]Decay [unit:s]", 3, 0.3, 10, 0.01);
velSens   = hslider("h:[0]Piano/[4]Velocity Sensitivity", 0.8, 0, 1, 0.01);
panDepth  = hslider("h:[1]Auto-Pan/[0]Depth", 0.5, 0, 1, 0.01) : si.smoo;
panRate   = hslider("h:[1]Auto-Pan/[1]Rate [unit:Hz]", 4, 0.1, 10, 0.01);

twoPi = 2 * ma.PI;
phasor(f) = (+(f / ma.SR) : ma.frac) ~ _;
op(f, pm) = sin(twoPi * phasor(f) + pm);   // a sine operator with a phase input

// key scaling: the decay halves every two octaves above middle C
keyDecay = decay * (261.63 / freq) ^ 0.5;
velocity = 1 - velSens + velSens * gain;

body = op(freq, bodyIndex * velocity * en.adsre(0.001, keyDecay * 0.5, 0, 0.3, gate) * op(freq, 0));
tine = op(freq, tineIndex * velocity * en.adsre(0.001, 0.08, 0, 0.1, gate) * op(freq * 14, 0));

ampEnv = en.adsre(0.001, keyDecay, 0, 0.4, gate);

process = (body + tineLevel * tine) * ampEnv * gain * 0.35;

// stereo auto-pan applied once to the voice sum
effect = _ <: *(0.5 + 0.5 * pan), *(0.5 - 0.5 * pan)
with { pan = panDepth * os.osc(panRate); };
