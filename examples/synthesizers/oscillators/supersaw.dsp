// Supersaw
// Seven sawtooth oscillators, slightly detuned around the played note and
// spread across the stereo field, give the thick "supersaw" sound of trance
// leads and pads. The detune amount spreads the outer saws more than the
// inner ones; a mix control balances the center saw against the six side
// saws; a high-pass filter that follows the note removes the low rumble of
// the beating, as in the classic design.
//
// Signal flow: freq -> 7 detuned saws (fixed start phases) -> constant-power
//              pan per saw -> sum to stereo -> high-pass at the note
//              frequency -> ADSR -> gain
// Techniques: par(i, 7, ...) with per-voice constants taken from lists with
// ba.take, os.sawNp (alias-suppressed saw with a phase offset), constant-power
// panning with sin/cos, fi.highpass, en.adsr, polyphony with [nvoices:8].

declare name "Supersaw";
declare description "Seven detuned, stereo-spread alias-suppressed sawtooth oscillators with note-tracking high-pass";
declare category "synthesizers/oscillators";
declare tags "supersaw, unison, detune, sawtooth, stereo, polyphonic, instrument";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

detune = hslider("h:Supersaw/[0]Detune", 0.35, 0, 1, 0.01) : si.smoo;
mix    = hslider("h:Supersaw/[1]Side Mix", 0.6, 0, 1, 0.01) : si.smoo;
spread = hslider("h:Supersaw/[2]Stereo Spread", 0.8, 0, 1, 0.01) : si.smoo;
attack  = hslider("h:Envelope/[0]Attack [unit:s]", 0.02, 0.001, 4, 0.001);
release = hslider("h:Envelope/[1]Release [unit:s]", 0.4, 0.01, 6, 0.01);

N = 7;
// relative detune of each saw (outer saws spread more), in semitones at
// full detune; the center saw (index 3) stays on pitch
offsets = (-0.95, -0.55, -0.2, 0, 0.21, 0.57, 0.93);
// fixed start phases, so that the saws do not start in phase
phases  = (0.11, 0.73, 0.37, 0, 0.59, 0.23, 0.87);
// stereo position of each saw, -1 left .. +1 right
pans    = (-1, 0.66, -0.33, 0, 0.33, -0.66, 1);

sawVoice(i) = os.sawNp(2, f, ba.take(i + 1, phases)) * amp
with {
    f   = freq * 2 ^ (detune * ba.take(i + 1, offsets) / 12);
    amp = ba.if(i == 3, 1 - 0.5 * mix, mix * 0.5);
};

// constant-power pan of one mono signal
pan(p) = _ <: *(cos(a)), *(sin(a))
with { a = (p * spread + 1) * ma.PI / 4; };

saws = par(i, N, sawVoice(i) : pan(ba.take(i + 1, pans))) :> _, _;

env = en.adsr(attack, 0.3, 0.8, release, gate);

// the gain leaves room for chords: four loud notes stay below 1
process = saws : par(c, 2, fi.highpass(2, freq) : *(env * gain * 0.21));
