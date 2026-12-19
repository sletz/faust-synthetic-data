// Chord arpeggiator
// Plays the notes of a held chord one after the other at a tempo-synced
// rate, over one to three octaves, in one of four orders: up, down,
// up-down (the top and bottom notes are not repeated) and random. The chord
// is chosen by a root note and a chord type of four notes; the arpeggio
// drives a plucked square-wave voice.
//
// With L = 4 * octaves notes in the arpeggio and a step counter s that
// grows at each clock tick, the index of the note to play is
//   up: s mod L     down: L - 1 - (s mod L)
//   up-down: j = s mod (2L - 2), index = j if j < L else 2L - 2 - j
//   random: a random integer in [0, L) drawn at each tick
// and the note is  root + interval[index mod 4] + 12 * int(index / 4).
//
// Signal flow: tempo -> clock ticks -> step counter -> index (by mode)
//              -> chord table -> MIDI note -> frequency -> voice
// Techniques: chord tables as lists read with ba.selectn, integer
// arithmetic (int, %), a counter of ticks written with ~, ba.latch to draw
// the random index, en.adsr on the clock's gate, select2 to pick the mode.

declare name "Arpeggiator";
declare description "Tempo-synced chord arpeggiator with up, down, up-down and random orders over 1-3 octaves";
declare category "control";
declare tags "arpeggiator, chord, sequencer, tempo, random, pattern";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

stop    = checkbox("h:[0]Arpeggio/[0]Stop");
tempo   = hslider("h:[0]Arpeggio/[1]Tempo [unit:BPM]", 100, 40, 240, 0.1);
perBeat = nentry("h:[0]Arpeggio/[2]Rate [style:menu{'1/4':1;'1/8':2;'1/8 triplet':3;'1/16':4}]", 4, 1, 4, 1);
mode    = nentry("h:[0]Arpeggio/[3]Order [style:radio{'Up':0;'Down':1;'Up-down':2;'Random':3}]", 2, 0, 3, 1);
octaves = hslider("h:[0]Arpeggio/[4]Octaves", 2, 1, 3, 1);
gateLen = hslider("h:[0]Arpeggio/[5]Gate [unit:%]", 40, 5, 100, 1) / 100;
root    = hslider("h:[1]Chord/[0]Root [unit:MIDI]", 57, 36, 72, 1);
chord   = nentry("h:[1]Chord/[1]Type [style:menu{'Major':0;'Minor':1;'Dominant 7':2;'Major 7':3;'Minor 7':4;'Sus 4':5;'Diminished 7':6}]", 4, 0, 6, 1);
level   = hslider("h:[1]Chord/[2]Level [unit:dB]", -9, -60, 0, 0.1) : ba.db2linear : si.smoo;

// interval of chord note i (0..3) above the root; triads repeat the octave
interval(i) = ba.selectn(7, chord,
    (0, 4, 7, 12) : ba.selectn(4, i),
    (0, 3, 7, 12) : ba.selectn(4, i),
    (0, 4, 7, 10) : ba.selectn(4, i),
    (0, 4, 7, 11) : ba.selectn(4, i),
    (0, 3, 7, 10) : ba.selectn(4, i),
    (0, 5, 7, 12) : ba.selectn(4, i),
    (0, 3, 6, 9)  : ba.selectn(4, i));

// clock: a phase ramp, one cycle per arpeggio note
phase = os.lf_sawpos(tempo / 60 * perBeat) * (1 - stop);
tick  = phase < phase';                    // a new note starts
gate  = (phase < gateLen) * (1 - stop);

s = int(tick) : (+ ~ _);                   // ticks counted so far
L = 4 * int(octaves);

up      = s % L;
down    = L - 1 - up;
upDown  = select2(j < L, 2 * L - 2 - j, j) with { j = s % max(1, 2 * L - 2); };
random  = int((no.noise + 1) / 2 * L) : min(L - 1) : ba.latch(tick);

index = up, down, upDown, random : ba.selectn(4, mode);
note  = root + interval(index % 4) + 12 * int(index / 4);

voice = os.square(ba.midikey2hz(note)) : fi.lowpass(2, 2500) : *(en.adsr(0.002, 0.15, 0.3, 0.08, gate));

process = voice * level;
