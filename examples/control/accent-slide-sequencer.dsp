// Sequencer with accents and slides, as an environment
// The sequencer of an acid bass line. Each step has a note, an octave, and
// three switches: it plays or not, it is accented, it slides into the next
// one. A slide does two things: the note is held until the next step, whose
// envelope therefore does not start again, and the pitch glides to it in
// about 60 ms. A pitch that glides with a new attack is not a slide.
//
// The sequencer and the voice are two environments: groups of definitions, some
// of which are settings with a default value. A program takes one and replaces
// the settings it wants, between brackets; what depends on them follows:
//   sequencer[tempo = 90; note(s) = 7 * (s % 2);].key
// is the key of a sequencer at 90 BPM that plays a fifth on the odd steps. The
// pattern is a set of functions of the step number, so the sequencer does not
// know where the steps come from: a formula, a table, sliders. The voice gets
// the whole sequencer as one argument and reads the fields it needs.
//
// Here a step is one whole number instead of five controls, which makes a
// pattern sixteen values to store, send or automate:
//   bits 0-3  note, 0 to 11          bits 4-5  octave, 0 to 3
//   bit 6     accent (64)            bit 7     slide (128)
//   bit 8     the step plays (256)
// For instance 256 + 64 + 16 + 3 = 339 plays an accented E flat, an octave up.
//
// Whether a note was slid into is a property of the step before. The sequencer
// keeps it when it moves to the next step, rather than reading the pattern a
// second time at step - 1, which would be wrong after a change of length.
//
// Signal flow: tempo -> position -> step -> pattern -> (gate, key, accent,
//              tied) -> saw -> resonant low-pass <- envelope -> level
// Techniques: environment, its fields replaced with [name = value;], functions
// as settings, an environment passed as an argument, fields packed in an
// integer and read with >> and &, ba.sAndH on the change of step, a gate that
// stays up over a boundary, a one-pole glide switched by the previous step.

declare name "Accent and Slide Sequencer";
declare description "Sixteen-step bass sequencer with accents and tied slides, written as an environment whose settings and pattern functions are replaced";
declare category "control";
declare tags "sequencer, step sequencer, environment, explicit substitution, slide, accent, acid, bass, bit field, glide";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

// --- the sequencer. Settings first, then what a voice reads
sequencer = environment {
    run    = 1;
    tempo  = 120;               // BPM, four steps per beat
    length = 16;                // steps
    // the pattern: functions of the step number
    plays(s)  = 1;
    note(s)   = 0;              // semitones
    accent(s) = 0;
    slides(s) = 0;

    // a position counted in steps
    position = (+(run * tempo * 4 / 60 / ma.SR) : wrap) ~ _
    with { wrap(p) = ba.if(p >= length, 0, p); };
    step = int(position);

    // half a step, or the whole of it when it slides into the next one
    gate = run * plays(step) * ((position - step < 0.5) | slides(step));

    // 1 when this step was slid into: what the step before said on its last
    // sample. A pattern edited while a step sounds does not change it
    tied = (plays(step) & slides(step))' : ba.sAndH(step != step');

    // a rest keeps the key and the accent of the note before
    key      = note(step) : ba.sAndH(plays(step) | (ba.time == 0));
    accented = accent(step) : ba.sAndH(gate);
};

// --- the voice: a sawtooth and a resonant low-pass, played by a sequencer
voice = environment {
    root      = 33;             // MIDI key
    cutoff    = 350;            // Hz
    resonance = 0.75;
    envelope  = 2.5;            // octaves
    decay     = 0.3;            // s
    accent    = 0.7;
    glide     = 0.02;           // s: 95 % of the way in three times that

    sound(player) = os.sawtooth(pitch) : ve.moog_vcf_2bn(resonance, fc) : *(amp)
    with {
        pole  = ba.if(player.tied, ba.tau2pole(glide), 0);
        pitch = ba.midikey2hz(root + player.key) : si.smooth(pole);
        loud  = accent * player.accented;
        sweep = en.adsr(0.003, decay * (1 - 0.6 * loud), 0, 0.05, player.gate);
        fc    = cutoff * 2 ^ (envelope * sweep * (1 + 0.5 * loud)) : min(0.3 * ma.SR);
        amp   = en.adsr(0.003, 1.5, 0.6, 0.01, player.gate) * (1 + loud) / 2;
    };
};

// --- the pattern: sixteen numbers, and the bits of one of them
PLAY = 256; SLIDE = 128; ACCENT = 64; OCTAVE = 16;
defaults = (PLAY + ACCENT, PLAY, PLAY + OCTAVE + SLIDE, PLAY + 3,
            0, PLAY + ACCENT + 7, PLAY + SLIDE, PLAY + OCTAVE,
            PLAY, PLAY + 10 + SLIDE, PLAY + OCTAVE + ACCENT, 0,
            PLAY + 5, PLAY + SLIDE + ACCENT, PLAY + 3 + SLIDE, PLAY + OCTAVE + 3);
code(s) = par(i, 16, nentry("h:[1]Pattern/[%2i]%2i", ba.take(i + 1, defaults), 0, 511, 1))
        : ba.selectn(16, s) : int;
bits(first, count, s) = (code(s) >> first) & ((1 << count) - 1);

// --- the program: both environments with their settings on the interface
line = sequencer[
    run    = 1 - checkbox("h:[0]Transport/[0]Stop");
    tempo  = hslider("h:[0]Transport/[1]Tempo [unit:BPM]", 126, 40, 240, 0.1);
    length = hslider("h:[0]Transport/[2]Length [unit:steps]", 16, 1, 16, 1);
    plays(s)  = bits(8, 1, s);
    slides(s) = bits(7, 1, s);
    accent(s) = bits(6, 1, s);
    note(s)   = bits(0, 4, s) + 12 * bits(4, 2, s);
];

bass = voice[
    root      = hslider("h:[0]Transport/[3]Root [unit:MIDI]", 33, 24, 48, 1);
    cutoff    = hslider("h:[2]Voice/[0]Cutoff [unit:Hz][scale:log]", 350, 80, 3000, 1) : si.smoo;
    resonance = hslider("h:[2]Voice/[1]Resonance", 0.75, 0, 0.95, 0.01) : si.smoo;
    envelope  = hslider("h:[2]Voice/[2]Envelope [unit:oct]", 2.5, 0, 5, 0.01) : si.smoo;
    decay     = hslider("h:[2]Voice/[3]Decay [unit:ms]", 300, 50, 2000, 1) / 1000;
    accent    = hslider("h:[2]Voice/[4]Accent", 0.7, 0, 1, 0.01) : si.smoo;
];
level = hslider("h:[2]Voice/[5]Level [unit:dB]", -9, -40, 0, 0.1) : ba.db2linear : si.smoo;

process = bass.sound(line) : *(level);
