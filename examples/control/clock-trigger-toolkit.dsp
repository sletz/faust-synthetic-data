// Clock and trigger toolkit
// The basic timing signals of a sequencer or drum machine, each made with
// one function of basics.lib and envelopes.lib, and played by a small
// percussive voice so that each one is heard:
//   ba.pulse(P)        a one-sample trigger every P samples (the step clock),
//                      and every 4 P samples for the downbeat accent
//   ba.pulsen(n, P)    a gate n samples long every P samples (gate length as
//                      a fraction of the step)
//   en.are             an exponential attack/release envelope that follows
//                      that gate
//   ba.countup(n, t)   the number of samples since the last trigger, used as
//                      a clock for a pitch drop that restarts at each step
//   ba.countdown(n, t) a one-shot timer: positive for exactly n samples after
//                      each trigger, it opens a short noise click
//   os.impulse         1 on the very first sample only: it starts a countdown
//                      that fades the output in, so the program never starts
//                      with a click
// All the clocks are counted in whole samples from the same start, so the
// pulses, the gate and the downbeat stay aligned.
//
// Signal flow: tempo -> step period P (samples)
//              -> clock, gate, downbeat -> envelope, pitch drop, click
//              -> sine + noise voice -> accent -> start fade-in -> out
// Techniques: integer sample periods, ba.pulse, ba.pulsen, ba.countup,
// ba.countdown, en.are, os.impulse, exp of an elapsed time.

declare name "Clock and Trigger Toolkit";
declare description "Step clock, gate, downbeat, elapsed-time counter and one-shot timer driving a percussive voice";
declare category "control";
declare tags "clock, trigger, gate, counter, timer, envelope, sequencer, ba.pulse";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tempo   = hslider("h:[0]Clock/[0]Tempo [unit:BPM]", 120, 40, 240, 0.1);
perBeat = nentry("h:[0]Clock/[1]Steps per Beat", 2, 1, 8, 1);
duty    = hslider("h:[0]Clock/[2]Gate Length [unit:%]", 40, 1, 99, 1) * 0.01;
attack  = hslider("h:[1]Voice/[0]Attack [unit:ms]", 2, 0.5, 100, 0.1) * 0.001;
release = hslider("h:[1]Voice/[1]Release [unit:ms]", 120, 5, 1000, 1) * 0.001;
pitch   = hslider("h:[1]Voice/[2]Pitch [unit:Hz] [scale:log]", 110, 40, 1000, 0.1);
drop    = hslider("h:[1]Voice/[3]Pitch Drop [unit:semitones]", 24, 0, 48, 0.1);
dropT   = hslider("h:[1]Voice/[4]Drop Time [unit:ms]", 30, 1, 300, 1) * 0.001;
click   = hslider("h:[1]Voice/[5]Click [unit:ms]", 1.5, 0, 10, 0.1);
accent  = hslider("h:[1]Voice/[6]Accent [unit:dB]", 6, 0, 12, 0.1) : ba.db2linear;
level   = hslider("h:[1]Voice/[7]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

// the step period, a whole number of samples
P = int(ma.SR * 60 / (tempo * perBeat));

stepClock = ba.pulse(P);                          // 1 at the start of each step
downbeat  = ba.pulse(4 * P);                      // 1 at the start of each group of 4
gateSig   = ba.pulsen(max(1, int(P * duty)), P);  // high for the first duty % of each step

amp = en.are(attack, release, gateSig);

// samples elapsed since the step started, turned into a pitch drop
elapsed = ba.countup(P, stepClock) / ma.SR;       // seconds
voiceFreq = pitch * 2 ^ (drop / 12 * exp(0 - elapsed / dropT));

// one-shot timer: positive during the click, counted in samples
clickLen = int(click * 0.001 * ma.SR);
clickOn = ba.countdown(clickLen, stepClock) > 0;

// the accent holds from one downbeat to the next step
accentGain = select2(isDown, 1, accent)
with { isDown = ba.countup(P, downbeat) < P; };

// fade-in over the first 20 ms after the program starts
fadeLen = int(0.02 * ma.SR);
fadeIn = 1 - ba.countdown(fadeLen, os.impulse) / fadeLen;

voice = os.osc(voiceFreq) * amp + no.noise * clickOn * 0.3;

process = voice * accentGain * fadeIn * level;
