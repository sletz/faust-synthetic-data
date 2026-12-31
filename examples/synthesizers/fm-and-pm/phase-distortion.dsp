// Phase distortion synthesizer
// Phase distortion, the technique of a family of mid-1980s digital
// synthesizers, reads a cosine with a bent phase instead of a straight one.
// When the phase runs fast during the first part of the cycle and slowly
// during the rest, the cosine becomes a sawtooth-like wave; when it jumps and
// waits, a square-like wave; when a faster cosine is windowed by a falling
// ramp at each cycle, a resonant, filter-like peak appears. A distortion
// amount of 0 always gives a pure cosine, and an envelope on the amount
// plays the role of a filter envelope.
//
// Signal flow: phasor -> phase bending (saw | square | resonance) by the
//              distortion amount (knob * envelope) -> cosine -> DC blocker
//              -> amplitude envelope -> gain
// Techniques: piecewise-linear phase transfer functions written with ba.if
// and min; window sync (cos of phase * ratio, multiplied by a ramp that
// reaches 0 at the end of the cycle, so the wave stays continuous);
// ba.selectn between the three waves; en.adsr for distortion and amplitude.

declare name "Phase Distortion";
declare description "Phase distortion synth: bent-phase cosine giving saw, square and resonant waves under an envelope";
declare category "synthesizers/fm-and-pm";
declare tags "phase distortion, cosine, waveshaping, resonance, envelope, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

wave    = nentry("[0]Wave [style:menu{'Saw':0;'Square':1;'Resonance':2}]", 0, 0, 2, 1);
amount  = hslider("[1]Distortion", 0.8, 0, 1, 0.01) : si.smoo;
envAmt  = hslider("[2]Envelope Depth", 0.7, 0, 1, 0.01) : si.smoo;
dDecay  = hslider("[3]Distortion Decay [unit:s]", 0.8, 0.01, 4, 0.01);
dSus    = hslider("[4]Distortion Sustain", 0.3, 0, 1, 0.01);
release = hslider("[5]Release [unit:s]", 0.3, 0.01, 4, 0.01);

phase = (+(freq / ma.SR) : ma.frac) ~ _;
twoPi = 2 * ma.PI;

// distortion amount 0..0.98, shaped by its envelope
dist = amount * (1 - envAmt + envAmt * en.adsr(0.002, dDecay, dSus, release, gate)) * 0.98;

// sawtooth: the phase reaches the half cycle early (at d), then slows down
sawPhase(p) = ba.if(p < d, 0.5 * p / d, 0.5 + 0.5 * (p - d) / (1 - d))
with { d = 0.5 - 0.5 * dist; };

// square: the phase rises to 0.5 in a time d, waits, then rises to 1
squarePhase(p) = ba.if(p < 0.5, min(p / (2 * d), 0.5), 0.5 + min((p - 0.5) / (2 * d), 0.5))
with { d = 0.5 - 0.5 * dist; };

// resonance: a cosine at 1..9 times the pitch, restarted at each cycle and
// faded out by a falling ramp so that the cycle joins without a jump
resonance(p) = (1 - p) * (1 - cos(twoPi * p * ratio)) - 0.5
with { ratio = 1 + 8 * dist; };

// the cosine read with a bent phase, inverted so that each cycle starts low
readCos(p) = 0 - cos(twoPi * p);

pd = ba.selectn(3, int(wave), readCos(sawPhase(phase)),
                              readCos(squarePhase(phase)),
                              resonance(phase));

ampEnv = en.adsr(0.003, 1, 0.8, release, gate);

// the gain leaves room for chords: four loud notes stay below 1
process = pd : fi.dcblocker : *(ampEnv * gain * 0.2);
