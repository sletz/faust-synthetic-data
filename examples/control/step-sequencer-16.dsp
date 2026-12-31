// 16-step sequencer driving a bass voice
// A classic analog-style step sequencer: sixteen steps, each with its own
// pitch slider and rest switch, read in turn at a tempo in sixteenth
// notes, with an adjustable pattern length, gate length and swing. It plays
// a small acid-style voice: a sawtooth through a resonant low-pass whose
// cutoff is struck by a decaying envelope at each active step.
//
// The position in the pattern is a single accumulator counted in steps:
//   pos <- (pos + rate / SR) mod length,  step = int(pos), phase = frac(pos)
// Swing delays the odd steps: their gate opens later in the step. A step
// plays when it is on and its phase is between the swing delay and the gate
// length; the pitch of the step is read with ba.selectn among the sixteen
// sliders.
//
// Signal flow: tempo -> step accumulator -> (step index -> pitch slider,
//              on switch; phase -> gate) -> saw -> moog filter <- envelope
// Techniques: the accumulator with fmod in a ~ loop, par to build the 16
// sliders and switches with %i labels, ba.selectn to read the current one,
// en.adsr and en.ar triggered by the step gate, ve.moog_vcf_2bn,
// a bargraph showing the current step.

declare name "Step Sequencer 16";
declare description "Sixteen-step pitch sequencer with length, gate, swing and an acid bass voice";
declare category "control";
declare tags "sequencer, step sequencer, clock, swing, bass, acid, pattern";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

N = 16;

run     = 1 - checkbox("h:[0]Transport/[0]Stop");
tempo   = hslider("h:[0]Transport/[1]Tempo [unit:BPM]", 124, 40, 240, 0.1);
len     = hslider("h:[0]Transport/[2]Length [unit:steps]", 16, 1, 16, 1);
gateLen = hslider("h:[0]Transport/[3]Gate [unit:%]", 50, 5, 100, 1) / 100;
swing   = hslider("h:[0]Transport/[4]Swing [unit:%]", 10, 0, 50, 1) / 100;
root    = hslider("h:[0]Transport/[5]Root [unit:MIDI]", 36, 24, 60, 1);

// a default pattern, in semitones above the root
pattern = (0, 0, 12, 0, 3, 0, 15, 7, 0, 12, 0, 10, 3, 0, 7, 5);

// a checkbox starts unchecked, so the switches are "Rest" switches: every
// step plays until it is muted. The labels are sorted as text: [%2i] pads the
// number, so that step 10 comes after step 9 and not after step 1
pitch(i) = vslider("h:[1]Pitch/[%2i]%i [unit:st]", ba.take(i + 1, pattern), 0, 24, 1);
rest(i)  = checkbox("h:[2]Rest/[%2i]%i");
pitches  = par(i, N, pitch(i));
actives  = par(i, N, 1 - rest(i));

cutoff = hslider("h:[3]Voice/[0]Cutoff [unit:Hz] [scale:log]", 300, 60, 4000, 1) : si.smoo;
envAmt = hslider("h:[3]Voice/[1]Env amount [unit:oct]", 3, 0, 5, 0.01) : si.smoo;
res    = hslider("h:[3]Voice/[2]Resonance", 0.7, 0, 0.95, 0.01) : si.smoo;
decay  = hslider("h:[3]Voice/[3]Decay [unit:ms]", 250, 20, 2000, 1) / 1000;
level  = hslider("h:[3]Voice/[4]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

rate = tempo / 60 * 4 * run;                // sixteenth notes per second
pos  = (+(rate / ma.SR) : fmod(_, max(1, len))) ~ _;
step = int(pos) : hbargraph("h:[0]Transport/[6]Step", 0, 15);
phase = ma.frac(pos);

// odd steps start later by the swing amount
start = swing * (step % 2);
gate  = run * (actives : ba.selectn(N, step)) * (phase >= start) * (phase < start + gateLen * (1 - start));

note = root + (pitches : ba.selectn(N, step));
freq = ba.midikey2hz(note);

voice = os.sawtooth(freq) : ve.moog_vcf_2bn(res, fc) : *(amp)
with {
    filterEnv = en.ar(0.003, decay, gate);
    fc  = cutoff * 2 ^ (envAmt * filterEnv) : min(0.3 * ma.SR);
    amp = en.adsr(0.003, 0.1, 0.8, 0.02, gate) * level;
};

process = voice;
