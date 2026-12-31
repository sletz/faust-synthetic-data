// Marimba bar with tube resonator
// A marimba bar is a free-free wooden bar. Its natural modes are far from
// harmonic (about 1 : 2.76 : 5.40 for a plain bar), so makers carve an arch
// under the bar until the second mode sits two octaves above the first and
// the third about three octaves and a major third above it (1 : 4 : 10).
// Under the bar hangs a tube closed at the bottom, tuned to the fundamental:
// a closed-open tube resonates at odd multiples of its frequency and
// reinforces the first mode, which is why the marimba sounds so round.
//
// The bar is four resonant modes written from the primitives: two-pole
// filters whose poles come from the frequency and the T60 of each mode.
// The strike position weights the modes by a sine approximation of their
// shapes: struck in the middle, the antisymmetric second and fourth modes
// are silent; struck near the end, all of them ring. The mallet is a raised
// cosine force pulse, shorter (brighter) for harder mallets. The tube is a
// feedback comb with a negative sign, whose loop is half a period long.
//
// Signal flow: gate -> mallet pulse -> 4 bar modes (sum) -> + tube comb -> out
// Techniques: a resonator written with ~ and mem, par/sum over a table with
// ba.take, a mode-shape weighting computed with sin, a negative feedback
// comb filter as a closed-tube resonator.

declare name "Marimba Bar";
declare description "Tuned marimba bar (1:4:10 modes) with a strike position and a closed tube resonator";
declare category "physical-models/percussion-modal";
declare tags "marimba, bar, modal synthesis, resonator, tube, mallet, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 262, 60, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

hardness  = hslider("[0]Mallet hardness", 0.4, 0, 1, 0.01);
strikePos = hslider("[1]Strike position", 0.3, 0.05, 0.5, 0.01);
decay     = hslider("[2]Decay [unit:s]", 1.2, 0.2, 4, 0.01);
tubeLevel = hslider("[3]Tube resonator", 0.6, 0, 1, 0.01);

// tuned bar: ratios, relative gains and relative decay of each mode
ratios  = (1, 3.99, 9.9, 17.3);
gains   = (1, 0.5, 0.25, 0.12);
lengths = (1, 0.35, 0.15, 0.08);
nModes = ba.count(ratios);

// two-pole resonator with an impulse response of amplitude 1
resonator(f, t60) = *(sin(w)) : + ~ (_ <: *(2 * r * cos(w)), (mem : *(0 - r * r)) :> _)
with {
    w = 2 * ma.PI * f / ma.SR;
    r = 0.001 ^ (1 / (t60 * ma.SR));
};

barMode(k) = resonator(f, decay * ba.take(k + 1, lengths)) * g
with {
    f = freq * ba.take(k + 1, ratios);
    // mode k has k+1 half-waves: zero at the middle for the odd k
    shape = abs(sin((k + 1) * ma.PI * strikePos));
    g = ba.take(k + 1, gains) * shape * (f < 0.45 * ma.SR);
};

bar = _ <: par(k, nModes, barMode(k)) :> _;

// closed-open tube: y = x - g * y(n - SR/(2 f)), resonances at f, 3f, 5f...
// scaled by (1 - g) for a peak gain of 1 at the resonances
tube = + ~ (de.fdelay(4096, ma.SR / (2 * freq) - 1) : *(0 - fb)) : *(1 - fb)
with { fb = 0.001 ^ (1 / (2 * freq * 0.5)); };   // 0.5 s ring time

// mallet: raised-cosine pulse from 1.5 to 0.2 periods of the fundamental;
// its area (the momentum given to the bar) is the same at every hardness
mallet = (1 - cos(2 * ma.PI * age / width)) * (age < width) * gain / width
with {
    width = ma.SR / freq * (1.5 - 1.3 * hardness);
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
};

// the gain leaves room for chords: four loud notes stay below 1
process = mallet : bar <: _, (tube : fi.dcblocker : *(tubeLevel)) :> *(0.5);
