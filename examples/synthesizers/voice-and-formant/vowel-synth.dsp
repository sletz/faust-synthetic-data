// Vowel synthesizer
// A source-filter voice written from the primitives. The source is a
// Rosenberg glottal pulse (a smooth opening, a faster closing, then the
// closed phase), differentiated to model the radiation at the lips, plus
// breath noise that follows the pulse. The filter is three resonators in
// parallel, tuned to the first three formants of a male voice. The "Vowel"
// control moves continuously through a, e, i, o, u by interpolating between
// the formant frequencies of neighbouring vowels.
//
// Signal flow: freq (+ vibrato) -> phasor -> glottal pulse -> derivative
//              + breath noise -> 3 parallel formant resonators -> sum
//              -> * ADSR envelope -> output
// Techniques: the Rosenberg (1971) pulse shape written with select2, formant
// frequencies from Peterson and Barney (1952), a two-pole resonator written
// with ~ and mem and normalized to unit gain at its peak, ba.selectn to read
// the vowel tables, linear interpolation between vowels, en.adsr.

declare name "Vowel Synth";
declare description "Glottal pulse through three formant resonators, morphing between the vowels a, e, i, o, u";
declare category "synthesizers/voice-and-formant";
declare tags "voice, vowel, formant, glottal pulse, source-filter, rosenberg";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq   = hslider("freq [unit:Hz]", 130, 60, 600, 0.01);
gain   = hslider("gain", 0.6, 0, 1, 0.01);
gate   = button("gate");
vowel  = hslider("[0]Vowel [style:knob]", 0, 0, 4, 0.01) : si.smoo;  // a e i o u
breath = hslider("[1]Breath", 0.15, 0, 1, 0.01);
vibDepth = hslider("[2]Vibrato Depth [unit:%]", 0.6, 0, 3, 0.01) / 100;
vibRate  = hslider("[3]Vibrato Rate [unit:Hz]", 5.2, 3, 8, 0.01);

//----------------------------- source --------------------------------------
pitch = freq * (1 + vibDepth * os.osc(vibRate));
phase = (+(pitch / ma.SR) : ma.frac) ~ _;

// glottal flow over one period: opening (0..Tp), closing (Tp..Tp+Tn), closed
rosenberg(p) = select2(p < tp, select2(p < tp + tn, 0, closing), opening)
with {
    tp = 0.4;
    tn = 0.16;
    opening = 0.5 * (1 - cos(ma.PI * p / tp));
    closing = cos(0.5 * ma.PI * (p - tp) / tn);
};

flow = rosenberg(phase);
// derivative of the flow, scaled so that its size does not depend on pitch
excitation = (flow - flow') * ma.SR / pitch * 0.2;
source = excitation + breath * 0.3 * no.noise * flow;

//----------------------------- formants ------------------------------------
// formant frequencies (Hz) of the vowels a, e, i, o, u
F1 = (730, 530, 270, 570, 300);
F2 = (1090, 1840, 2290, 840, 870);
F3 = (2440, 2480, 3010, 2410, 2240);

// value of a table at the continuous vowel position
morph(table) = lo + (hi - lo) * fr
with {
    i = int(vowel);
    fr = vowel - i;
    lo = table : ba.selectn(5, i);
    hi = table : ba.selectn(5, min(i + 1, 4));
};

// two-pole resonator, unit gain at its peak
resonator(f, bw) = *(b0) : (+ ~ feedback)
with {
    r = exp(0 - ma.PI * bw / ma.SR);
    th = 2 * ma.PI * f / ma.SR;
    b0 = (1 - r) * sqrt(1 - 2 * r * cos(2 * th) + r * r);
    feedback = _ <: *(2 * r * cos(th)), (mem : *(r * r)) : -;
};

vocalTract = _ <: resonator(morph(F1), 80),
                  resonator(morph(F2), 100) * 0.5,
                  resonator(morph(F3), 140) * 0.25 :> _;

envelope = en.adsr(0.04, 0.1, 0.9, 0.25, gate) * gain;

// the gain leaves room for chords: four loud notes stay below 1
process = source : vocalTract : *(envelope) : ma.tanh : *(0.6);
