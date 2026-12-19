// Chord resonator
// A bank of tuned resonators that makes any input ring at the notes of a
// chord: drums, noise or speech come out as a harmonic pad. Each of the four
// chord notes gets a resonator at its fundamental and at its next two
// harmonics, whose ring time is set by Decay and whose upper partials fade
// with Brightness. The notes are spread across the stereo field.
//
// Signal flow: (L + R) / 2 -> 4 notes x 3 partials of two-pole resonators
//              -> per-note pan -> sum -> wet/dry mix
// Techniques: a two-pole resonator written from the primitives (recursive
// difference equation with ~, pole radius from the T60 decay time,
// zeros at dc and Nyquist), chord tables written with pattern matching,
// ba.midikey2hz, nested par and sum, si.smoo on the frequencies so that a new
// chord glides instead of clicking.

declare name "Chord Resonator";
declare description "Resonator bank tuned to a chord: four notes with three harmonics each, panned in stereo";
declare category "effects/spectral";
declare tags "resonator, chord, filter bank, harmonic, sympathetic, pad";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

root   = hslider("[0]Root [unit:MIDI]", 48, 24, 72, 1);
chord  = nentry("[1]Chord [style:menu{'major':0;'minor':1;'sus4':2;'major 7':3;'minor 7':4;'dominant 7':5}]", 3, 0, 5, 1);
decay  = hslider("[2]Decay [unit:s]", 1.5, 0.1, 8, 0.01);
bright = hslider("[3]Brightness", 0.5, 0, 1, 0.01);
spread = hslider("[4]Spread", 0.7, 0, 1, 0.01) : si.smoo;
mix    = hslider("[5]Mix", 0.6, 0, 1, 0.01) : si.smoo;

// Semitones above the root of note n (0..3) for each chord type.
// The triads double the root an octave up as their fourth note.
interval(0, n) = ba.take(n + 1, (0, 4, 7, 12));
interval(1, n) = ba.take(n + 1, (0, 3, 7, 12));
interval(2, n) = ba.take(n + 1, (0, 5, 7, 12));
interval(3, n) = ba.take(n + 1, (0, 4, 7, 11));
interval(4, n) = ba.take(n + 1, (0, 3, 7, 10));
interval(5, n) = ba.take(n + 1, (0, 4, 7, 10));

// the chord type is chosen at run time among the six tables
noteFreq(n) = ba.midikey2hz(root + semis) : si.smoo
with {
    semis = par(c, 6, interval(c, n)) : ba.selectn(6, chord);
};

// Two-pole resonator at f Hz: poles at radius r and angle w, zeros at
// z = 1 and z = -1 so that it rejects dc. The (1 - r^2)/2 factor gives a
// peak gain close to 1 whatever the decay.
resonator(f) = (x - x'') * (1 - r * r) / 2 : (+ ~ feedback)
with {
    x = _;
    w = 2 * ma.PI * min(f, 0.45 * ma.SR) / ma.SR;
    r = 0.001 ^ (1 / (decay * ma.SR)); // amplitude falls 60 dB in `decay` s
    feedback(y) = 2 * r * cos(w) * y - r * r * y';
};

// a note: fundamental and two harmonics, the harmonics weighted by Brightness
note(n) = _ <: sum(h, 3, resonator(noteFreq(n) * (h + 1)) * bright ^ h);

pan(p) = _ <: *(cos(a)), *(sin(a)) with { a = (p + 1) * ma.PI / 4; };
position(n) = spread * (2 * n / 3 - 1); // -spread .. +spread

wetGain = 4; // the narrow resonances keep only a small part of a broadband input

bank = _ <: par(n, 4, note(n) : pan(position(n))) :> _, _;

// the dry pair and the wet pair, mixed
process = _, _ <: (*(1 - mix), *(1 - mix)),
                  ((+ : *(0.5)) : bank : *(wetGain * mix), *(wetGain * mix))
               :> _, _;
