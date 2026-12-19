// Synth brass
// A polyphonic synthesizer brass patch. Brass sounds get their character
// from the attack: the filter opens quickly and then settles (the "blat"),
// the pitch starts slightly flat and rises to the note in a few tens of
// milliseconds, and vibrato only appears once the note has been held for a
// while. Two slightly detuned sawtooth waves feed a two-pole resonant
// low-pass filter; its cutoff follows the velocity, so that loud notes are
// brighter, as with a real horn.
//
// Signal flow: freq * (pitch scoop) * (delayed vibrato) -> 2 detuned saws
//              -> Moog-style low-pass (cutoff from envelope and velocity)
//              -> amplitude ADSR -> gain
// Techniques: os.sawtooth; en.adsr for the filter "blat" (decay to a lower
// sustain); en.ar for the pitch scoop; en.asr with a long attack to fade the
// vibrato in; ve.moog_vcf_2bn with the cutoff in Hz; velocity to brightness.

declare name "Synth Brass";
declare description "Polyphonic synth brass with filter blat, pitch scoop, delayed vibrato and velocity brightness";
declare category "synthesizers/subtractive";
declare tags "brass, polyphonic, filter envelope, vibrato, velocity, lead";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

detune    = hslider("h:[0]Tone/[0]Detune [unit:cent]", 6, 0, 25, 0.1) : si.smoo;
cutoff    = hslider("h:[0]Tone/[1]Cutoff [unit:Hz] [scale:log]", 500, 80, 8000, 1) : si.smoo;
blat      = hslider("h:[0]Tone/[2]Blat [unit:oct]", 2.5, 0, 5, 0.01) : si.smoo;
velBright = hslider("h:[0]Tone/[3]Velocity Brightness [unit:oct]", 1.5, 0, 3, 0.01) : si.smoo;
resonance = hslider("h:[0]Tone/[4]Resonance", 0.3, 0, 0.9, 0.01) : si.smoo;
scoop     = hslider("h:[1]Expression/[0]Pitch Scoop [unit:cent]", 40, 0, 200, 1) : si.smoo;
vibDepth  = hslider("h:[1]Expression/[1]Vibrato Depth [unit:cent]", 15, 0, 60, 1) : si.smoo;
vibRate   = hslider("h:[1]Expression/[2]Vibrato Rate [unit:Hz]", 5.5, 2, 9, 0.01);
vibDelay  = hslider("h:[1]Expression/[3]Vibrato Delay [unit:s]", 0.6, 0, 3, 0.01);
release   = hslider("h:[1]Expression/[4]Release [unit:s]", 0.25, 0.01, 3, 0.01);

cents(c) = 2 ^ (c / 1200);

// the pitch starts `scoop` cents flat and reaches the note in about 60 ms
scoopEnv = 1 - en.ar(0.001, 0.06, gate);
// vibrato fades in over `vibDelay` seconds while the key is held
vibrato  = vibDepth * os.osc(vibRate) * en.asr(vibDelay + 0.01, 1, 0.1, gate);
pitch    = freq * cents(vibrato - scoop * scoopEnv);

oscs = os.sawtooth(pitch * cents(-detune)) + os.sawtooth(pitch * cents(detune));

// filter envelope: fast attack, decay to a lower sustain ("blat")
filterEnv = en.adsr(0.04, 0.35, 0.45, release, gate);
cutoffHz  = cutoff * 2 ^ (blat * filterEnv + velBright * gain) : min(14000);

ampEnv = en.adsr(0.03, 0.2, 0.85, release, gate);

process = oscs * 0.15 : ve.moog_vcf_2bn(resonance, cutoffHz) : *(ampEnv * gain);
