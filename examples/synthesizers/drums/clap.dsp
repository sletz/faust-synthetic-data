// Hand clap
// A clap is several hands hitting within a few milliseconds: here, three
// short bursts of noise a few milliseconds apart, then a fourth burst with a
// longer decay, all through a band-pass filter around 1 kHz. A small reverb
// adds the room tail that makes an electronic clap sound wide.
//
// Signal flow: gate -> time since the hit -> sum of 4 delayed exponential
//              bursts -> * noise -> band-pass -> dry + reverb -> output
// Techniques: a "time since trigger" counter written from the primitives
// (it counts down from a large value so that nothing plays before the first
// hit), each burst as (t >= onset) * exp((onset - t) / tau), sum over a
// list with ba.take, fi.bandpass, re.mono_freeverb for the tail.

declare name "Hand Clap";
declare description "Electronic hand clap: staggered noise bursts, band-pass filter and room tail";
declare category "synthesizers/drums";
declare tags "drum, clap, noise, bursts, reverb, 808";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate    = button("gate");
spread  = hslider("[0]Spread", 1, 0.5, 2, 0.01);   // scales the burst spacing
tail    = hslider("[1]Tail [unit:ms]", 120, 30, 500, 1) / 1000;
center  = hslider("[2]Tone [unit:Hz] [scale:log]", 1100, 500, 3000, 1);
room    = hslider("[3]Room", 0.3, 0, 1, 0.01) : si.smoo;
level   = hslider("[4]Level", 0.7, 0, 1, 0.01) : si.smoo;

trig = gate : ba.impulsify;

// seconds since the last hit; large before the first one
elapsed = (bigN - remaining) / ma.SR
with {
    bigN = 1000000;
    remaining = (step ~ _);
    step(r) = select2(trig > 0, max(r - 1, 0), bigN);
};

// one burst: silent before its onset, then an exponential decay
burst(onset, tau) = (t >= onset) * exp((onset - t) / tau)
with { t = elapsed; };

onsets = (0.0, 0.011, 0.023);   // seconds, before scaling by Spread

envelope = sum(i, 3, burst(ba.take(i + 1, onsets) * spread, 0.004))
         + burst(0.035 * spread, tail);

clap = no.noise * envelope : fi.bandpass(1, center * 0.6, center * 1.6);

process = clap <: _, (re.mono_freeverb(0.82, 0.5, 0.4, 0) : *(room))
        :> *(1.5 * level) : ma.tanh;
