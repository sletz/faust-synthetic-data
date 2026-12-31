// On-demand second layer
// A voice of two layers: a filtered sawtooth always, and a costly second
// layer (seven detuned sawtooths through a resonant low-pass) that the
// player switches on and off. `if` or `select2` would not save anything
// here: both branches of a selection are computed on every sample, and the
// one not chosen is thrown away. `ondemand(C)` runs its body only on the
// samples where its first input, the clock, is not 0, so a switched-off
// layer costs nothing.
//
// Two rules make it sound right. The body holds its last output while it
// does not run, so the layer is multiplied by its switch outside, where a
// held sample would otherwise go on as a DC offset. And the body's own
// delays and recursions advance only on the samples where it runs: an
// envelope or a gate edge computed inside would miss the notes played while
// the layer was off. The envelope is computed outside, on every sample, and
// passed in.
// Four notes held for 10 s (faustprobe --time, 8 voices): 55 ms of compute
// with the layer off, 144 ms on, and 134 ms off when the layer is computed
// on every sample (`(!, stack)` in place of `ondemand(stack)`).
//
// Needs faust-rs: `ondemand` is not in faust 2.98 (`declare compiler`).
//
// Signal flow: gate -> en.adsr -> envelope (outside)
//              freq -> sawtooth -> low-pass -> layer 1
//              (switch, freq, envelope) -> ondemand(7 sawtooths -> resonant
//              low-pass) -> * switch -> layer 2
// Techniques: ondemand with a checkbox as its clock, the arity rule of
// ondemand (one more input than its body), signals passed into a clocked
// body, par and :> for the detuned stack, fi.resonlp.

declare name "On-Demand Layer";
declare description "Two-layer voice whose costly second layer runs under ondemand only when switched on";
declare category "synthesizers/subtractive";
declare tags "ondemand, clock domain, layer, supersaw, cpu, polyphonic, faust-rs";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare compiler "faust-rs";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 2000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

layer2On = checkbox("[1]Layer 2 [tooltip:the detuned stack; costs nothing when off]");
mix = hslider("[2]Layer 2 level", 0.6, 0, 1, 0.01) : si.smoo;
spread = hslider("[3]Detune [unit:cents]", 12, 0, 50, 0.1) : si.smoo;
cutoff = hslider("[4]Cutoff [unit:Hz][scale:log]", 2500, 100, 12000, 1) : si.smoo;

// computed on every sample, for both layers
envelope = en.adsr(0.01, 0.3, 0.7, 0.4, gate);

layer1 = os.sawtooth(freq) : fi.lowpass(2, cutoff);

// the costly layer: its inputs are sampled when it runs
stack(f, e, cents) = par(k, 7, os.sawtooth(f * ba.cent2ratio(cents * (k - 3) / 3.0))) :> /(7)
                   : fi.resonlp(min(cutoff * 1.5, 16000), 3, 1) : *(e);

layer2 = (layer2On, freq, envelope, spread) : ondemand(stack) : *(layer2On * mix);

// the gain leaves room for chords: four loud notes stay below 1
process = (layer1 * envelope + layer2) * gain * 0.22 <: _, _;
