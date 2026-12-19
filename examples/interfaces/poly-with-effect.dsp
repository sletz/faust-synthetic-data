// Polyphonic instrument with a shared effect (the `effect` convention)
// A polyphonic FM electric-piano voice followed by a stereo chorus and echo
// that all the voices share. In a Faust program, besides `process`, an
// `effect` definition names a processor that the polyphonic architectures
// (faust2jack -effect auto, faust2juce, faust2daisy, the web players, the
// Faust IDE...) instantiate once and connect to the sum of the voices.
// Writing the effect into `process` instead would copy it into every voice:
// eight choruses and eight echoes for eight voices, each echo tail cut when
// its voice is stolen.
//
//   process = voice;        // 0 -> 2, copied nvoices times
//   effect  = chorus : echo; // 2 -> 2, one instance after the mix
//
// The voice is a two-operator FM: a sine carrier at freq whose phase is
// modulated by a sine at freq (ratio 1), with a modulation index that
// decays faster than the amplitude, so the attack is bright and the tail
// pure. Each voice is panned according to its key, low notes to the left.
//
// Signal flow: [voice x nvoices: FM pair -> envelope -> key pan] -> sum
//              -> effect: chorus (2 modulated delays) -> ping-pong echo
// Techniques: the freq/gain/gate convention, phase modulation written with
// os.oscp, en.adsr and en.ar envelopes, de.fdelay modulated by two LFOs
// for the chorus, a cross-coupled feedback echo with ~ and ro.cross.

declare name "Poly With Effect";
declare description "Polyphonic FM electric piano whose chorus and echo are a shared `effect`";
declare category "interfaces";
declare tags "polyphony, effect, midi, fm, chorus, echo, electric piano";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

// ---------------- the voice (process): one copy per note
freq = hslider("freq [unit:Hz]", 440, 20, 20000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

brightness = hslider("h:[0]Piano/[0]Brightness", 2.5, 0, 6, 0.01);
decay      = hslider("h:[0]Piano/[1]Decay [unit:s]", 1.5, 0.2, 6, 0.01);

voice = os.oscp(freq, index * modulator) * amp * 0.25 <: *(1 - pan), *(pan)
with {
    modulator = os.osc(freq);
    index = brightness * gain * en.ar(0.001, decay * 0.25, gate);   // fades first
    amp   = gain * en.adsr(0.002, decay, 0, 0.15, gate);
    key   = ba.hz2midikey(freq);
    pan   = 0.5 + (key - 64) / 96 : max(0.1) : min(0.9);
};

process = voice;

// ---------------- the shared effect: chorus then ping-pong echo
chorusDepth = hslider("h:[1]Effect/[0]Chorus depth [unit:ms]", 2, 0, 6, 0.01) : si.smoo;
echoTime    = hslider("h:[1]Effect/[1]Echo time [unit:ms]", 375, 50, 1000, 1) : si.smoo;
echoFb      = hslider("h:[1]Effect/[2]Echo feedback", 0.4, 0, 0.85, 0.01);
echoMix     = hslider("h:[1]Effect/[3]Echo mix", 0.25, 0, 1, 0.01) : si.smoo;

chorusLine(rate, phase) = de.fdelay(2048, (8 + chorusDepth * (1 + os.oscp(rate, phase)) / 2) * ma.SR / 1000);
// dry L, R plus a modulated copy of each, summed back to two channels
chorus = _, _ <: _, _, chorusLine(0.7, 0), chorusLine(0.9, 1.7) :> *(0.7), *(0.7);

// the feedback path crosses the channels: each repeat changes side
pingPong = (si.bus(2), si.bus(2) :> par(i, 2, de.fdelay(131072, echoTime * ma.SR / 1000)))
         ~ (ro.cross(2) : par(i, 2, *(echoFb)));
echo = _, _ <: _, _, (pingPong : par(i, 2, *(echoMix))) :> _, _;

effect = chorus : echo;
