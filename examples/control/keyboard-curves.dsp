// Keyboard curves
// How a key becomes a sound: curves drawn with a few points, between what the
// keyboard sends and what the voice receives. Velocity goes through a curve of
// five points, three of them movable, to suit a light or a heavy hand. The key
// goes through three others: the low notes ring longer, are brighter for their
// pitch, and may be louder or softer than the high ones, as on a piano. An
// ordinary slider would set one value for all the keys.
//
// ba.bpf reads as a sentence: start here, go through these points, end there.
// Outside its ends a curve keeps its last value. Each note reads the curves when
// it starts and keeps what it read: a knob that moves shapes the next note, and
// does not click in those that ring.
//
// Signal flow: gain -> velocity curve -> level and brightness
//              freq -> key -> decay, brightness and level curves
//              sawtooth and square -> low-pass -> decaying envelope -> output
// Techniques: ba.bpf with start, point, curve and end, sliders as points of a
// curve, ba.latch on the gate, key scaling, the freq/gain/gate convention.

declare name "Keyboard Curves";
declare description "Polyphonic plucked synth whose velocity response and key scaling are breakpoint curves";
declare category "control";
declare tags "breakpoint function, velocity curve, key scaling, keyboard tracking, polyphony, midi, mapping";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 8000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

quarter  = hslider("h:[0]Velocity Curve/[0]At 32 [style:knob]", 0.1, 0, 1, 0.01);
half     = hslider("h:[0]Velocity Curve/[1]At 64 [style:knob]", 0.35, 0, 1, 0.01);
most     = hslider("h:[0]Velocity Curve/[2]At 96 [style:knob]", 0.65, 0, 1, 0.01);
lowKeys  = hslider("h:[1]Key Scaling/[0]Low Keys [unit:dB] [style:knob]", 0, -12, 6, 0.1) : ba.db2linear;
highKeys = hslider("h:[1]Key Scaling/[1]High Keys [unit:dB] [style:knob]", -3, -12, 6, 0.1) : ba.db2linear;
ring     = hslider("h:[1]Key Scaling/[2]Ring [style:knob] [tooltip:multiplies the decay of all the keys]", 1, 0.2, 3, 0.01);

key = ba.hz2midikey(freq);
read = ba.latch(gate);   // the value of a curve when the note starts

// what the hand plays, and what the voice hears
touch = gain : ba.bpf.start(0, 0) : ba.bpf.point(0.25, quarter) : ba.bpf.point(0.5, half)
             : ba.bpf.point(0.75, most) : ba.bpf.end(1, 1) : read;

// seconds: from the lowest A of a piano to its highest C, bent towards the short decays
decay = key : ba.bpf.start(21, 9) : ba.bpf.curve(0.35, 60, 2.5) : ba.bpf.curve_end(0.35, 108, 0.3) : *(ring) : read;

// cutoff in multiples of the note: a low note needs its harmonics to be heard
harmonics = key : ba.bpf.start(21, 24) : ba.bpf.point(48, 10) : ba.bpf.point(72, 5) : ba.bpf.end(108, 2) : read;

loudness = key : ba.bpf.start(36, lowKeys) : ba.bpf.point(60, 1) : ba.bpf.end(96, highKeys) : read;

envelope = en.adsr(0.002, decay, 0, 0.15, gate);
cutoff   = freq * (1 + harmonics * touch * envelope) : min(0.45 * ma.SR);

voice = os.sawtooth(freq) * 0.6 + os.square(freq * 1.003) * 0.4
      : fi.lowpass(2, cutoff) : *(envelope * touch * loudness);

// the gain leaves room for chords: four loud notes stay below 1
process = voice * 0.2 <: _, _;
