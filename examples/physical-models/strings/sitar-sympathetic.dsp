// Sitar with jawari bridge and sympathetic strings
// A plucked string with the buzzing bridge of the sitar and tambura (the
// jawari), followed by a bank of sympathetic strings that ring when the
// played notes match their tuning.
//
// Jawari: the string rests on a wide, gently curved bridge and grazes it on
// one side of its motion. A simple stand-in for this contact is a one-sided
// compressive curve inside the string loop: the part of the wave that rises
// above the bridge height is flattened, which adds harmonics while the note
// is loud and lets the string ring clean again as it decays. The curve never
// returns more than it receives, so the loop cannot become unstable. Without
// buzz the string is a plain Karplus-Strong loop.
//
// Sympathetic strings: eleven strings tuned to a just-intonation scale above a
// tonic, each a lightly damped feedback comb filter. They are fed by a small
// part of the played sound (coupling through the bridge) and are shared by
// all voices, so they are in the polyphonic `effect`, which outputs stereo
// (strings spread left and right).
//
// Signal flow: voice: gate -> pluck burst -> string loop (jawari curve)
//              effect: voices -> sympathetic comb bank (stereo) + dry -> out
// Techniques: a one-sided nonlinearity inside a feedback loop, allpass
// fractional tuning, a pluck burst made of a ramp and noise, `effect` for the shared resonators,
// par with ba.take over a list of ratios, T60-based loop gains.

declare name "Sitar Sympathetic";
declare description "Plucked string with a buzzing jawari bridge and a bank of sympathetic strings";
declare category "physical-models/strings";
declare tags "sitar, tambura, jawari, sympathetic strings, plucked string, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:6]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 293.66, 60, 1200, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

buzz  = hslider("[0]Buzz", 0.6, 0, 1, 0.01);
decay = hslider("[1]Decay [unit:s]", 6, 0.5, 20, 0.01);

// ---------- the played string (one per voice) ----------
period = ma.SR / freq;

pluck = (ramp * 0.6 + no.noise * 0.4) * (age < period * 0.5) * gain
with {
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
    ramp = 1 - 4 * age / period;      // half a period, from 1 to -1
};

// jawari: above the bridge height the string is flattened against the
// curved bridge; the crests that rise above it are compressed. The curve
// never gives more than it receives (|bridge(x)| <= |x|), so the loop stays
// stable, and below the bridge height the string is linear again: the buzz
// fades as the note decays.
height = 0.08;
bridge(x) = select2(x > height, x, height + (x - height) * (1 - 0.9 * buzz));

// tuning: integer delay + fractional allpass, as in the Karplus-Strong example
whole = int(period - 1.5);
frac  = period - 1 - whole;                 // ~ (1) + FIR (1) take the rest
allpass(c) = _ <: *(c), mem :> + ~ *(-c);
tuning = allpass((1 - frac) / (1 + frac));

// gentle linear-phase loss filter: one sample of delay, unity gain at DC
lossFilter = _ <: *(0.06), @(1) * 0.88, @(2) * 0.06 :> _;
loopGain = 0.001 ^ (1 / (freq * select2(gate > 0, 0.3, decay)));

string = + ~ (@(max(0, whole - 1)) : tuning : bridge : lossFilter : *(loopGain));

// the gain leaves room for chords: four loud notes stay below 1
process = pluck : string : fi.dcblocker : *(0.26);

// ---------- the sympathetic strings (shared by all voices) ----------
tonic    = hslider("[2]Sympathetic tonic [unit:Hz]", 146.83, 100, 300, 0.01);
coupling = hslider("[3]Sympathetic level", 0.5, 0, 1, 0.01) : si.smoo;

ratios = (1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8, 2, 9/4, 5/2, 3);
nSymp = ba.count(ratios);

// a sympathetic string: a feedback comb (de.fdelay is enough here: its
// linear interpolation adds a little damping, welcome on resonators)
average = _ <: _, mem :> *(0.5);       // half a sample of delay
sympathetic(r) = + ~ (de.fdelay(4096, ma.SR / f - 1.5) : average : *(g))
with {
    f = tonic * r;
    g = 0.001 ^ (1 / (f * 8));         // 8 s ring time
};

// odd strings to the left, even strings to the right
bank = _ <: par(i, nSymp, sympathetic(ba.take(i + 1, ratios)))
     : par(i, nSymp, _ <: *(1 - i % 2), *(i % 2)) :> _, _;

effect = _ <: (_ <: _, _), (*(0.04 * coupling) : bank : *(0.4), *(0.4))
       :> fi.dcblocker, fi.dcblocker;
