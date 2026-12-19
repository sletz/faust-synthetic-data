// Pulsar synthesizer
// Pulsar synthesis, after Curtis Roads (Microsound, 2001): a train of short
// grains, the pulsars, repeats at the pulsar rate. Each period starts with a
// pulsaret (a few cycles of a sine wave under a window) and is silent for the
// rest. The pulsar rate sets the rhythm or, above about 20 Hz, the pitch; the
// pulsaret frequency sets a formant that stays where it is when the rate
// changes. Two pulsaret trains with different formants are summed, and
// random masking drops some pulsars, which turns a steady tone into a
// crackling, irregular texture.
//
// Signal flow: rate -> period phasor -> pulsaret phase = phase / duty
//              -> sine(formant cycles) * window, for 2 formants
//              -> * mask (random, drawn once per period) -> output
// Techniques: written from the primitives: a phasor with ~ and ma.frac, the
// duty cycle as the ratio of pulsaret length to period, select2 to keep the
// pulsaret inside its share of the period, a window that blends Hann and
// rectangular shapes, a random value held for one period with ba.latch.

declare name "Pulsar Synth";
declare description "Pulsar synthesis: trains of windowed sine pulsarets with two formants and random masking";
declare category "synthesizers/granular";
declare tags "pulsar, granular, microsound, formant, roads, masking";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate     = hslider("[0]Pulsar Rate [unit:Hz] [scale:log]", 60, 1, 500, 0.01) : si.smoo;
formant1 = hslider("[1]Formant 1 [unit:Hz] [scale:log]", 700, 50, 5000, 1) : si.smoo;
formant2 = hslider("[2]Formant 2 [unit:Hz] [scale:log]", 1900, 50, 5000, 1) : si.smoo;
balance  = hslider("[3]Formant Balance", 0.4, 0, 1, 0.01) : si.smoo;
cycles   = hslider("[4]Cycles per Pulsaret", 3, 1, 12, 0.1);
shape    = hslider("[5]Window Shape", 0.8, 0, 1, 0.01);  // 0 rectangular, 1 Hann
masking  = hslider("[6]Masking", 0.2, 0, 1, 0.01);
level    = hslider("[7]Level", 0.5, 0, 1, 0.01) : si.smoo;

// phase of the pulsar period, from 0 to 1
period = (+(rate / ma.SR) : ma.frac) ~ _;
newPeriod = period < period';

// one pulsaret train: `cycles` cycles of a sine at `formant` Hz, then silence
pulsaret(formant) = select2(inside, 0, sin(2 * ma.PI * cycles * p) * window)
with {
    duty = min(cycles * rate / formant, 1);   // share of the period it uses
    p = period / duty;                        // 0 to 1 during the pulsaret
    inside = p < 1;
    hann = 0.5 - 0.5 * cos(2 * ma.PI * p);
    window = shape * hann + (1 - shape);
};

// each period passes or not; the random draw is held for the whole period
mask = (no.noise * 0.5 + 0.5) : ba.latch(newPeriod) : >(masking);

pulsars = pulsaret(formant1) * (1 - balance) + pulsaret(formant2) * balance;

process = pulsars * mask : fi.dcblocker : *(level);
