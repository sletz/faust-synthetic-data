// Sequencer with accents and slides, one number per step
// The sequencer of an acid bass line. Each step has a note, an octave, and
// three switches: it plays or not, it is accented, it slides into the next
// one. A slide does two things: the note is held until the next step, whose
// envelope therefore does not start again, and the pitch glides to it in
// about 60 ms. A pitch that glides with a new attack is not a slide.
//
// A step is one whole number instead of five controls, which makes a pattern
// sixteen values to store, send or automate:
//   bits 0-3  note, 0 to 11          bits 4-5  octave, 0 to 3
//   bit 6     accent (64)            bit 7     slide (128)
//   bit 8     the step plays (256)
// For instance 256 + 64 + 16 + 3 = 339 plays an accented E flat, an octave up.
//
// Whether a note was slid into is a property of the step before. The sequencer
// keeps the number of that step when it moves to the next one, rather than
// reading the pattern a second time at step - 1, which would be wrong after a
// change of length or a jump.
//
// Signal flow: tempo -> position -> step -> number -> bits -> (gate, pitch,
//              accent) -> saw -> resonant low-pass <- envelope -> level
// Techniques: fields packed in an integer and read with >> and &, ba.sAndH on
// the change of step, a gate that stays up over a boundary, a one-pole glide
// switched by the previous step, en.adsr that a held gate does not restart.

declare name "Accent and Slide Sequencer";
declare description "Sixteen-step bass sequencer with accents and tied slides, each step packed in one integer";
declare category "control";
declare tags "sequencer, step sequencer, slide, accent, acid, bass, bit field, packing, glide";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 16;
run    = 1 - checkbox("h:[0]Transport/[0]Stop");
tempo  = hslider("h:[0]Transport/[1]Tempo [unit:BPM]", 126, 40, 240, 0.1);
len    = hslider("h:[0]Transport/[2]Length [unit:steps]", 16, 1, 16, 1);
root   = hslider("h:[0]Transport/[3]Root [unit:MIDI]", 33, 24, 48, 1);

cutoff = hslider("h:[2]Voice/[0]Cutoff [unit:Hz][scale:log]", 350, 80, 3000, 1) : si.smoo;
res    = hslider("h:[2]Voice/[1]Resonance", 0.75, 0, 0.95, 0.01) : si.smoo;
envMod = hslider("h:[2]Voice/[2]Envelope [unit:oct]", 2.5, 0, 5, 0.01) : si.smoo;
decay  = hslider("h:[2]Voice/[3]Decay [unit:ms]", 300, 50, 2000, 1) / 1000;
accent = hslider("h:[2]Voice/[4]Accent", 0.7, 0, 1, 0.01) : si.smoo;
level  = hslider("h:[2]Voice/[5]Level [unit:dB]", -9, -40, 0, 0.1) : ba.db2linear : si.smoo;

// --- the pattern
PLAY = 256; SLIDE = 128; ACCENT = 64; OCTAVE = 16;
defaults = (PLAY + ACCENT, PLAY, PLAY + OCTAVE + SLIDE, PLAY + 3,
            0, PLAY + ACCENT + 7, PLAY + SLIDE, PLAY + OCTAVE,
            PLAY, PLAY + 10 + SLIDE, PLAY + OCTAVE + ACCENT, 0,
            PLAY + 5, PLAY + SLIDE + ACCENT, PLAY + 3 + SLIDE, PLAY + OCTAVE + 3);
steps = par(i, N, nentry("h:[1]Pattern/[%2i]%2i", ba.take(i + 1, defaults), 0, 511, 1));

// --- the clock: a position counted in steps, sixteenth notes
position = (+(run * tempo * 4 / 60 / ma.SR) : wrap) ~ _
with { wrap(p) = ba.if(p >= len, 0, p); };
step  = int(position);
phase = position - step;

// --- the bits of a step
now       = steps : ba.selectn(N, step) : int;
note(s)   = (s & 15) + 12 * ((s >> 4) & 3);
accent1(s) = (s >> 6) & 1;
slides(s) = (s >> 7) & 1;
plays(s)  = (s >> 8) & 1;

// the step before: what `now` was on the last sample of it. A pattern edited
// while the step sounds changes `now`, not `before`
moved  = step != step';
before = now' : ba.sAndH(moved);
tied   = plays(before) & slides(before);        // this step was slid into

// half a step, or the whole of it when it slides into the next one
gate = run * plays(now) * ((phase < 0.5) | slides(now));

// --- the voice. The pitch follows the notes that play, not the rests
target = ba.midikey2hz(root + note(now)) : ba.sAndH(plays(now) | (ba.time == 0));
pitch  = target : si.smooth(pole)
with { pole = ba.if(tied, ba.tau2pole(0.02), 0); };        // 95 % of the way in 60 ms

loud  = accent * accent1(now) : ba.sAndH(gate);
sweep = en.adsr(0.003, decay * (1 - 0.6 * loud), 0, 0.05, gate);
fc    = cutoff * 2 ^ (envMod * sweep * (1 + 0.5 * loud)) : min(0.3 * ma.SR);
amp   = en.adsr(0.003, 1.5, 0.6, 0.01, gate) * (1 + loud) / 2;

process = os.sawtooth(pitch) : ve.moog_vcf_2bn(res, fc) : *(amp * level);
