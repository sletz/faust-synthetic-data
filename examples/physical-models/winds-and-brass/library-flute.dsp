// Library flute
// A polyphonic flute on top of pm.fluteModel, the waveguide flute of the
// physmodels library. The tube is built from library blocks: a closed head,
// an open tube segment up to the embouchure, the embouchure itself (the jet
// and its nonlinear table, driven by the breath pressure), a second tube
// segment down to the open foot, and the foot's low-pass reflection. The
// flute is tuned by length: pm.f2l turns the MIDI frequency into the tube
// length that the model maps to that pitch.
//
// The breath comes from pm.blower: a pressure envelope plus low-passed
// noise (the turbulence of the air) and a vibrato. Soft notes get a slower
// attack, so the tone builds up more gently. The mouth position moves the embouchure
// along the tube and changes the colour of the tone (and the pitch by a few
// cents; further out the flute jumps to another mode, so the range is narrow).
//
// Signal flow: gate -> envelope -> pm.blower (noise, vibrato)
//              -> pm.fluteModel(tube length, mouth position) -> out
// Techniques: pm. library waveguide flute, pm.blower for the breath,
// pm.f2l for the tuning, en.adsr with a velocity-dependent attack.

declare name "Library Flute";
declare description "Polyphonic flute from pm.fluteModel with pm.blower breath noise and vibrato";
declare category "physical-models/winds-and-brass";
declare tags "flute, waveguide, physmodels, breath, vibrato, wind, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:6]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 440, 130, 1200, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

mouthPos  = hslider("[0]Mouth position", 0.5, 0.45, 0.55, 0.01) : si.smoo;
noiseAmt  = hslider("[1]Breath noise", 0.03, 0, 0.1, 0.001);
vibRate   = hslider("[2]Vibrato rate [unit:Hz]", 5, 3, 8, 0.01);
vibDepth  = hslider("[3]Vibrato depth", 0.01, 0, 0.04, 0.001);

// a soft note takes longer to speak
attack = 0.03 + 0.1 * (1 - gain);
envelope = en.adsr(attack, 0.1, 0.9, 0.1, gate);

// blower(pressure, breathGain, breathCutoff, vibratoFreq, vibratoGain)
breath = pm.blower(envelope * 0.9, noiseAmt, 2000, vibRate, vibDepth * envelope);

// the gain leaves room for chords: four loud notes stay below 1
process = pm.fluteModel(pm.f2l(freq), mouthPos, breath) : *(0.14 + 0.14 * gain);
