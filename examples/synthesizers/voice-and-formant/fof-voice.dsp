// FOF voice
// Formant-wave-function (FOF) synthesis, the method of the CHANT program
// (Rodet, 1984), written from the primitives. At the start of every period
// of the fundamental, each formant emits a grain: a sine at the formant
// frequency with a smooth attack and an exponential decay. The decay rate
// sets the formant bandwidth, the attack time its skirt. Grains last longer
// than a period, so four grain slots take turns: slot k starts the grains of
// periods k, k+4, k+8... and fades its grain out during its last period.
//
// Signal flow: freq -> period phasor -> tick on each period -> round-robin
//              slot -> 4 slots x 3 formants: age since the slot's tick ->
//              sin(2 pi fc age) * attack * exp(-pi bw age) * end fade
//              -> sum -> * ADSR envelope -> output
// Techniques: phasor and tick written with ~ and ma.frac, a round-robin
// counter, a per-slot age counter reset by ~ *(1 - trig), the FOF grain
// formula, par over slots and formants with ba.take, en.adsr.

declare name "FOF Voice";
declare description "Formant-wave-function synthesis from primitives: overlapping formant grains at the pitch period";
declare category "synthesizers/voice-and-formant";
declare tags "fof, formant, voice, chant, granular, rodet, singing";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 147, 60, 600, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");
f1   = hslider("[0]Formant 1 [unit:Hz] [scale:log]", 650, 200, 1200, 1) : si.smoo;
f2   = hslider("[1]Formant 2 [unit:Hz] [scale:log]", 1080, 500, 3000, 1) : si.smoo;
f3   = hslider("[2]Formant 3 [unit:Hz] [scale:log]", 2650, 1500, 4500, 1) : si.smoo;
bandwidth = hslider("[3]Bandwidth [unit:Hz]", 80, 30, 300, 1);
attackMs  = hslider("[4]Attack [unit:ms]", 3, 0.5, 10, 0.1);
vibrato   = hslider("[5]Vibrato [unit:%]", 0.5, 0, 3, 0.01) / 100;

K = 4;   // grain slots

pitch = freq * (1 + vibrato * sin(2 * ma.PI * os.lf_sawpos(5.3)));
period = (+(pitch / ma.SR) : ma.frac) ~ _;
tick = period < period';
slot = tick : (+ : %(K)) ~ _;

// formant k: frequency, relative bandwidth, amplitude
centers = (f1, f2, f3);
widths  = (1.0, 1.2, 1.6);
amps    = (1.0, 0.5, 0.3);

// one FOF grain, `age` seconds after its start
fof(fc, bw, age) = sin(2 * ma.PI * fc * age) * attack * exp(0 - ma.PI * bw * age)
with {
    tex = attackMs / 1000;
    attack = select2(age < tex, 1, 0.5 - 0.5 * cos(ma.PI * age / tex));
};

grainSlot(k) = sum(j, 3, fof(ba.take(j + 1, centers),
                             bandwidth * ba.take(j + 1, widths), age)
                        * ba.take(j + 1, amps)) * endFade
with {
    trig = tick & (slot == k);
    age = (+(1 / ma.SR) : min(1)) ~ *(1 - trig) : *(1 - trig);
    // the slot is reused K periods later: fade out during the last one
    endFade = max(0, min(1, K - age * pitch));
};

envelope = en.adsr(0.05, 0.1, 0.9, 0.3, gate) * gain;

// the gain leaves room for chords: four loud notes stay below 1
process = sum(k, K, grainSlot(k)) * envelope * 0.6 : ma.tanh : *(0.5);
