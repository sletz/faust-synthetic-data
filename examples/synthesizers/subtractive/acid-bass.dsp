// Acid bass
// A monophonic bass line voice in the style of the classic silver bass
// synthesizers of the early 1980s: one sawtooth or square oscillator, a
// resonant four-pole diode ladder filter with a fast decaying envelope, an
// accent that makes loud notes brighter, punchier and lets the filter sweeps
// pile up, and a slide that glides the pitch between tied notes.
//
// Signal flow: freq -> slide -> saw/square -> diode ladder (cutoff + decay
//              envelope + accent sweep) -> amplitude envelope -> soft clip
// Techniques: ve.diodeLadder with its normalized cutoff; accent derived from
// the velocity (gain above a threshold); an accent sweep that smooths the
// filter envelope with si.smooth so that repeated accents build up; a slide
// written as a one-pole recursion with ~ that can be switched off; ma.tanh as a
// gentle output saturation; [nvoices:1] for monophonic MIDI playing.

declare name "Acid Bass";
declare description "Monophonic acid bass: saw/square into a resonant diode ladder with decay envelope, accent and slide";
declare category "synthesizers/subtractive";
declare tags "acid, bass, diode ladder, accent, slide, monophonic, resonance";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:1]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 55, 20, 1000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

oscShape  = nentry("[0]Waveform [style:menu{'Saw':0;'Square':1}]", 0, 0, 1, 1);
cutoff    = hslider("[1]Cutoff [unit:Hz] [scale:log]", 300, 40, 5000, 1) : si.smoo;
resonance = hslider("[2]Resonance", 12, 0.7, 20, 0.01) : si.smoo;
envMod    = hslider("[3]Env Mod [unit:oct]", 3, 0, 6, 0.01) : si.smoo;
decay     = hslider("[4]Decay [unit:s]", 0.4, 0.05, 2, 0.01);
accentAmt = hslider("[5]Accent", 0.6, 0, 1, 0.01) : si.smoo;
slide     = checkbox("[6]Slide");
drive     = hslider("[7]Drive", 1.5, 1, 8, 0.01) : si.smoo;

// velocity above 0.75 counts as an accented note
accent = (gain > 0.75) * accentAmt;

// slide: a 60 ms glide when on, nearly instant when off; the recursion
// starts on the first note (1 - 1' is 1 on the first sample only)
pitch = step ~ _
with {
    p = ba.tau2pole(select2(slide, 0.0005, 0.06));
    step(prev) = ba.if(1 - 1', freq, freq + p * (prev - freq));
};

osc = select2(oscShape, os.sawtooth(pitch), os.square(pitch));

// filter envelope: instant attack, decay to 0; accented notes decay faster
filterEnv = en.adsr(0.003, decay * (1 - 0.5 * accent), 0, 0.02, gate);
// accent sweep: the smoothed envelope, which accumulates over fast accents
accentSweep = filterEnv * accent : si.smooth(ba.tau2pole(0.08));

cutoffHz = cutoff * 2 ^ (envMod * filterEnv + 3 * accentSweep) : min(16000);
normFreq = log10(cutoffHz / 20) / 3;

ampEnv = en.adsr(0.003, 1.5, 0.7, 0.01, gate) * (1 + 0.5 * accent);

saturate(x) = ma.tanh(drive * x) / drive;

process = osc * 0.5 : ve.diodeLadder(normFreq, resonance) : *(ampEnv) : saturate : *(0.7);
