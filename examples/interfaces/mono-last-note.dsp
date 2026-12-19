// Monophonic MIDI synth with last-note priority
// A monophonic lead that reads the keyboard itself instead of relying on
// the polyphonic voice allocator: each of the 25 keys from C3 (MIDI 48) to
// C5 (MIDI 72) has its own control with [midi:key N] metadata, which
// receives the velocity of note-on and note-off messages of that key (0 at
// note-off). The program then applies the rule of most monophonic
// synthesizers, last-note priority: the note that sounds is the most
// recently pressed key still held; releasing it falls back to the key held
// before, with a glide, without restarting the envelope (legato). A note
// played after all keys were released starts at its pitch, without glide.
//
// For each key k: held_k = velocity_k > 0, and age_k counts the samples
// since it was pressed (0 when it is up). The winner is the held key with
// the smallest age, found by folding the 25 (age, key) pairs with a
// comparison; ties go to the lower key. The gate is on while any key is
// held. When all keys are released, the last pitch is kept for the release.
// The gate button and Note slider play the synth without a keyboard.
//
// Signal flow: 25 key controls -> ages -> min fold -> note, gate, velocity
//              -> glide -> saw + sub square -> filter -> envelope
// Techniques: par with %k in the [midi:key] metadata, counters written with
// ~, a recursive fold over a list of pairs (pattern matching on the count),
// ba.sAndH to keep the last note, si.smooth with a pole set to 0 at
// note-on for the fingered portamento.

declare name "Mono Last-Note Synth";
declare description "Monophonic synth reading 25 MIDI keys with last-note priority, legato and glide";
declare category "interfaces";
declare tags "midi, monophonic, last note priority, legato, glide, keyboard, lead";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on]";

import("stdfaust.lib");

N = 25;
lowKey = 48;

// velocity of key k (0 when up), from its own MIDI note messages
velocity(k) = hslider("h:[2]Keys/%n [midi:key %n] [hidden:1]", 0, 0, 127, 1) with { n = lowKey + k; };

// a key's age: samples since it went down, 0 while it is up
age(k) = (+(1) : *(velocity(k) > 0)) ~ _;

// fold the (age, key) pairs; a key that is up gets a huge age so it never wins
candidate(k) = select2(age(k) > 0, BIG, age(k)), k with { BIG = 1073741824; };  // 2^30, an int
younger(a1, k1, a2, k2) = select2(a2 < a1, a1, a2), select2(a2 < a1, k1, k2);
fold(1) = _, _;
fold(n) = fold(n - 1), (_, _) : younger;

keysHeld = sum(k, N, velocity(k) > 0) > 0;
lastKey  = par(k, N, candidate(k)) : fold(N) : !, _;
lastVel  = par(k, N, velocity(k)) : ba.selectn(N, lastKey);

// --- playing without a keyboard
uiGate = button("[0]gate");
uiNote = hslider("[1]Note [unit:MIDI]", 60, 36, 84, 1);

gate = keysHeld | uiGate;
note = select2(keysHeld, uiNote, lowKey + lastKey) : ba.sAndH(gate);
vel  = select2(keysHeld, 100, lastVel) / 127 : ba.sAndH(gate);

glide   = hslider("[3]Glide [unit:ms]", 60, 0, 1000, 1) / 1000;
cutoff  = hslider("[4]Cutoff [unit:Hz] [scale:log]", 1500, 100, 8000, 1) : si.smoo;
release = hslider("[5]Release [unit:s]", 0.2, 0.01, 2, 0.01);

// fingered portamento: glide between legato notes (about 95% of the way
// in `glide`), but jump at once to a note played after a silence
pitch = note : si.smooth(select2(gate > gate', ba.tau2pole(glide / 3), 0));
f = ba.midikey2hz(pitch);

synth = os.sawtooth(f) + 0.5 * os.square(f / 2)
      : fi.resonlp(min(cutoff * (0.5 + vel), 0.45 * ma.SR), 1.5, 1)
      : *(en.adsr(0.005, 0.3, 0.7, release, gate) * vel * 0.3);

process = synth;
