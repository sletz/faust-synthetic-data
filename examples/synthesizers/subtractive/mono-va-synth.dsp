// Monophonic virtual analog synthesizer
// A classic monophonic synthesizer voice: two oscillators (the second
// detunable), a sub-oscillator one octave down and some noise, mixed into a
// four-pole ladder low-pass filter whose cutoff follows the keyboard and a
// filter envelope, then an amplitude envelope. A glide time makes the pitch
// slide from one note to the next.
//
// Signal flow: freq -> glide -> (osc 1, osc 2, sub, noise) -> mixer
//              -> ladder filter (cutoff + key tracking + envelope)
//              -> amplitude ADSR -> gain
// Techniques: os.sawtooth, os.square, os.triangle selected with ba.selectn;
// a glide written from primitives (a one-pole recursion that starts on the
// first note instead of sliding up from 0 Hz); cutoff modulation in octaves
// mapped to the normalized frequency of ve.moogLadder; two en.adsr;
// [nvoices:1] so that a MIDI host plays it as a monophonic instrument.

declare name "Mono VA Synth";
declare description "Monophonic two-oscillator virtual analog synth with sub, noise, ladder filter, envelopes and glide";
declare category "synthesizers/subtractive";
declare tags "virtual analog, monophonic, ladder filter, glide, adsr, bass, lead";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:1]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 110, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

osc1Shape = nentry("h:[0]Oscillators/[0]Osc 1 Shape [style:menu{'Saw':0;'Square':1;'Triangle':2}]", 0, 0, 2, 1);
osc2Shape = nentry("h:[0]Oscillators/[1]Osc 2 Shape [style:menu{'Saw':0;'Square':1;'Triangle':2}]", 0, 0, 2, 1);
osc2Semi  = hslider("h:[0]Oscillators/[2]Osc 2 Semitones", 0, -12, 12, 1);
osc2Cents = hslider("h:[0]Oscillators/[3]Osc 2 Detune [unit:cent]", 7, -50, 50, 1) : si.smoo;
osc2Level = hslider("h:[0]Oscillators/[4]Osc 2 Level", 0.7, 0, 1, 0.01) : si.smoo;
subLevel  = hslider("h:[0]Oscillators/[5]Sub Level", 0.4, 0, 1, 0.01) : si.smoo;
noiseLevel = hslider("h:[0]Oscillators/[6]Noise Level", 0, 0, 1, 0.01) : si.smoo;
glideTime = hslider("h:[0]Oscillators/[7]Glide [unit:s]", 0.08, 0, 1, 0.001);

cutoff    = hslider("h:[1]Filter/[0]Cutoff [unit:Hz] [scale:log]", 400, 30, 12000, 1) : si.smoo;
resonance = hslider("h:[1]Filter/[1]Resonance", 4, 0.7, 20, 0.01) : si.smoo;
envAmount = hslider("h:[1]Filter/[2]Env Amount [unit:oct]", 3, -2, 6, 0.01) : si.smoo;
keyTrack  = hslider("h:[1]Filter/[3]Key Tracking", 0.5, 0, 1, 0.01) : si.smoo;

fA = hslider("h:[2]Filter Envelope/[0]Attack [unit:s]", 0.005, 0.001, 4, 0.001);
fD = hslider("h:[2]Filter Envelope/[1]Decay [unit:s]", 0.3, 0.01, 4, 0.001);
fS = hslider("h:[2]Filter Envelope/[2]Sustain", 0.2, 0, 1, 0.01);
fR = hslider("h:[2]Filter Envelope/[3]Release [unit:s]", 0.3, 0.01, 4, 0.001);
aA = hslider("h:[3]Amp Envelope/[0]Attack [unit:s]", 0.005, 0.001, 4, 0.001);
aD = hslider("h:[3]Amp Envelope/[1]Decay [unit:s]", 0.2, 0.01, 4, 0.001);
aS = hslider("h:[3]Amp Envelope/[2]Sustain", 0.8, 0, 1, 0.01);
aR = hslider("h:[3]Amp Envelope/[3]Release [unit:s]", 0.2, 0.01, 4, 0.001);

// one-pole glide that jumps to the first value instead of rising from 0
glide(t, x) = step ~ _
with {
    p = ba.tau2pole(max(t, 0.0001));
    step(prev) = ba.if(1 - 1', x, x + p * (prev - x));
};

pitch = glide(glideTime, freq);

wave(shape, f) = ba.selectn(3, int(shape), os.sawtooth(f), os.square(f), os.triangle(f));

mixer = wave(osc1Shape, pitch)
      + osc2Level * wave(osc2Shape, pitch * 2 ^ ((osc2Semi + osc2Cents / 100) / 12))
      + subLevel * os.square(pitch / 2)
      + noiseLevel * no.noise;

filterEnv = en.adsr(fA, fD, fS, fR, gate);
ampEnv    = en.adsr(aA, aD, aS, aR, gate);

// cutoff in Hz: base * key tracking (relative to C3) * envelope in octaves
cutoffHz = cutoff * (pitch / 130.81) ^ keyTrack * 2 ^ (envAmount * filterEnv)
         : max(20) : min(18000);
normFreq = log10(cutoffHz / 20) / 3;   // the mapping that ve.moogLadder expects

process = mixer * 0.3 : ve.moogLadder(normFreq, resonance) : *(ampEnv * gain);
