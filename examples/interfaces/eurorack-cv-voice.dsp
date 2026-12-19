// Eurorack percussive voice for the Daisy Patch (CV and gate metadata)
// A complete voice for a modular system: oscillator, wavefolder, low-pass
// gate style filter and decay envelope, played by a gate and CVs, with an
// envelope CV out and a trigger out. Written for `faust2daisy -patch`,
// whose board description (patch.json) names the jacks and controls of the
// Daisy Patch so that a label can say [CV_in:1] instead of [adc:A0]:
//   [CV_in:1..4]    the four controls (knob and CV jack), read 0..1 and
//                   scaled linearly to the slider's range;
//   [gate_in:1..2]  the gate inputs, on a button (1 while the gate is high);
//   [CV_out:1..2]   the CV outputs (the board's DAC), from a bargraph whose
//                   range is mapped to the output range;
//   [gate_out:1]    the gate output, a digital pin written from a bargraph
//                   (high when the value is above 0.05).
// Pitch follows 1 V/octave when the 0..1 reading spans 5 V: a 0..60
// semitone slider gives 12 semitones per volt (adjust the range to the
// module's calibration). The same labels on another board need another
// description file (-config-file), or the raw pins ([adc:A0], [gpio:D20]).
// Every CV is smoothed except the gate, whose edges must stay sharp.
//
// Signal flow: gate -> trigger -> AR envelope -> (filter cutoff, VCA, CV out)
//   CV 1 pitch -> triangle -> wavefolder (CV 4) -> resonant low-pass
//   opened by the envelope (CV 2) -> VCA -> out; end of decay -> gate out
// Techniques: Daisy Patch metadata (CV_in, gate_in, CV_out, gate_out),
// linear CV to 1 V/oct pitch, ef.wavefold, fi.resonlp swept by en.ar
// (a low-pass gate), bargraphs as hardware outputs kept alive with attach.

declare name "Eurorack CV Voice";
declare description "Percussive modular voice for the Daisy Patch with CV and gate inputs, an envelope CV out and a trigger out";
declare category "interfaces";
declare tags "eurorack, daisy, cv, gate, hardware, embedded, wavefolder, metadata";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// ---------------- inputs
pitch = hslider("[0]Pitch [unit:semitones] [CV_in:1]", 24, 0, 60, 0.01) : si.smoo;
tone  = hslider("[1]Tone [CV_in:2]", 0.5, 0, 1, 0.001) : si.smoo;
decay = hslider("[2]Decay [unit:s] [CV_in:3]", 0.4, 0.02, 3, 0.001) : si.smoo : max(0.02);
fold  = hslider("[3]Fold [CV_in:4]", 0.3, 0, 1, 0.001) : si.smoo;
gate  = button("[4]Gate [gate_in:1]");

// ---------------- the voice
freq = 32.7 * 2 ^ (pitch / 12);                         // 0 V = C1
env  = en.ar(0.002, decay, gate);                       // starts on each rising gate

osc    = os.triangle(freq) * (1 + 3 * fold) : ef.wavefold(fold);   // 0: clean triangle
cutoff = 60 + (200 + 8000 * tone) * env;                // opens with the envelope
voice  = osc : fi.resonlp(cutoff, 1.2, 1) : *(env * 0.5);

// ---------------- outputs to the jacks
cvOut   = env : vbargraph("[5]Envelope [CV_out:1]", 0, 1);
// a short pulse when the envelope has died away: chain the next module
endOfDecay = (env < 0.01) & (env' >= 0.01);
trigOut = en.ar(0, 0.005, endOfDecay) : vbargraph("[6]End of decay [gate_out:1]", 0, 1);

process = voice : attach(_, cvOut) : attach(_, trigOut);
