// Circular membrane (tom-like drum, additive modal synthesis)
// An ideal circular membrane fixed at its rim vibrates in modes (m, n): m
// nodal diameters and n nodal circles. Their frequencies are proportional
// to the zeros of the Bessel functions J_m, which are not harmonic:
// 1, 1.59, 2.14, 2.30, 2.65, 2.92, 3.16, 3.50, 3.60, 3.65 for the first ten.
// This inharmonic spectrum is what makes a drum sound like a drum.
//
// Here each mode is synthesized directly as a decaying sine (additive modal
// synthesis): its phase is an accumulator and its amplitude an exponential
// r^t, both restarted by each strike, so every hit starts from silence at
// phase 0 with no click. The amplitude of a mode depends on where the drum
// is hit: near the center, J_m(x) grows like x^m, so a centered strike
// excites only the modes without nodal diameters (m = 0) and sounds dull and
// boomy, an off-center strike brings in the others. A hard hit also
// stretches the skin: all the frequencies start higher and fall back within
// a fraction of a second (tension modulation), the "dooo" of a tom.
//
// Signal flow: gate -> 10 decaying sines (phase accumulators with a pitch
//              glide, exponential envelopes) -> weighted sum -> out
// Techniques: additive synthesis with per-mode phase accumulators reset by
// a trigger, exponentials computed as pow(r, age), tables of Bessel-zero
// ratios and of nodal diameters read with ba.take in par.

declare name "Circular Membrane";
declare description "Tom-like drum: 10 circular-membrane modes (Bessel zeros) with strike position and pitch glide";
declare category "physical-models/percussion-modal";
declare tags "membrane, drum, tom, bessel, modal synthesis, additive, pitch glide, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 110, 40, 600, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

strikePos = hslider("[0]Strike position", 0.4, 0, 0.9, 0.01);
decay     = hslider("[1]Decay [unit:s]", 0.8, 0.1, 4, 0.01);
glide     = hslider("[2]Pitch glide [unit:%]", 6, 0, 25, 0.1) / 100;

// first ten modes: Bessel-zero ratio and number of nodal diameters m
ratios = (1.000, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501, 3.600, 3.652);
diams  = (0,     1,     2,     0,     3,     1,     4,     2,     0,     5);
nModes = ba.count(ratios);

trigger = gate > gate';
age = (+(1) : *(1 - trigger)) ~ _;           // samples since the strike
struck = max(trigger) ~ _;                   // 0 until the first strike

// tension modulation: the pitch starts (glide * gain) higher, falls in 0.15 s
bend = 1 + glide * gain * 0.001 ^ (age / (0.15 * ma.SR));

mode(k) = sin(2 * ma.PI * phase) * envelope * amp
with {
    ratio = ba.take(k + 1, ratios);
    m = ba.take(k + 1, diams);
    f = freq * ratio * bend;
    // phase accumulator in cycles, restarted by the strike
    phase = (+(f / ma.SR) : *(1 - trigger) : ma.frac) ~ _;
    // higher modes decay faster; r^age falls by 60 dB in t60
    t60 = decay / ratio;
    envelope = 0.001 ^ (age / (t60 * ma.SR)) * struck;
    // near the center J_m grows like x^m; higher modes are excited less
    amp = (strikePos ^ m) / ratio * (f < 0.45 * ma.SR);
};

// the gain leaves room for chords: four loud notes stay below 1
process = par(k, nModes, mode(k)) :> *(gain * 0.125);
