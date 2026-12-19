// Polyphonic MIDI instrument template
// The canonical skeleton of a Faust polyphonic instrument, filled with a
// small two-oscillator voice. The architecture (faust2jack, faust2juce,
// faust2daisy, the web players...) creates nvoices copies of `process`, and
// a voice allocator writes three controls of each copy at every MIDI note:
//   freq  (Hz, from the key number), gain (0..1, from the velocity),
//   gate  (1 while the key is held, 0 at note-off).
// Those three names are reserved; every other control is shared by all
// voices and can be mapped to MIDI with metadata:
//   [midi:pitchwheel]  the pitch bend, here +/-2 semitones,
//   [midi:ctrl 1]      the modulation wheel, here vibrato depth,
//   [midi:ctrl 64]     the sustain pedal, which keeps notes on after their
//                      key is released,
//   [midi:ctrl 7]      the channel volume.
// `declare options "[midi:on][nvoices:8]"` turns MIDI and polyphony on in
// the architectures that read it (or pass -midi -nvoices 8 to faust2xxx).
// The sustain only extends voices that were already sounding: a free voice
// whose gate never rose stays silent while the pedal is down.
//
// Signal flow: freq * bend * vibrato -> 2 detuned saws -> low-pass tracking
//              the key and velocity -> ADSR * gain -> volume
// Techniques: the freq/gain/gate convention, si.polySmooth so that the bend
// is not glided at note-on, a sustain latch written with ~, en.adsr,
// fi.lowpass with key tracking.

declare name "Poly MIDI Template";
declare description "Canonical polyphonic MIDI instrument: freq/gain/gate, pitch bend, mod wheel, sustain pedal";
declare category "interfaces";
declare tags "midi, polyphony, template, pitch bend, mod wheel, sustain, nvoices";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

// --- reserved polyphony controls, written by the voice allocator
freq = hslider("freq [unit:Hz]", 440, 20, 20000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

// --- shared controls mapped to MIDI messages
bend    = hslider("[0]Pitch bend [midi:pitchwheel] [unit:st]", 0, -2, 2, 0.001)
        : ba.semi2ratio : si.polySmooth(gate, 0.999, 1);
modWheel = hslider("[1]Vibrato [midi:ctrl 1]", 0, 0, 1, 0.001) : si.smoo;
sustain = hslider("[2]Sustain pedal [midi:ctrl 64]", 0, 0, 1, 1);
volume  = hslider("[3]Volume [midi:ctrl 7]", 0.7, 0, 1, 0.001) : si.smoo;

// --- other shared controls
detune  = hslider("[4]Detune [unit:cent]", 7, 0, 30, 0.1);
bright  = hslider("[5]Brightness", 4, 1, 16, 0.1);
release = hslider("[6]Release [unit:s]", 0.3, 0.01, 3, 0.01);

// the note stays on while its key is held, or while the pedal is down if
// it was already on: held = gate | (sustain & held')
held = ((gate > 0) | ((sustain > 0.5) & _)) ~ _;

vibrato = 1 + modWheel * 0.03 * os.osc(5.5);   // up to +/-0.5 semitone
f = freq * bend * vibrato;

oscillators = os.sawtooth(f * c), os.sawtooth(f / c) :> *(0.5)
with { c = 2 ^ (detune / 2400); };   // half the detune up, half down

cutoff = min(freq * bright * (0.5 + gain), 0.45 * ma.SR);
env = en.adsr(0.005, 0.2, 0.7, release, held);

process = oscillators : fi.lowpass(2, cutoff) : *(env * gain * volume * 0.3);
