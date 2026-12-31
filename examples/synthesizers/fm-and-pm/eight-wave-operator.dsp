// FM with eight-wave operators
// The small FM synthesizers of the late 1980s gave their operators more than
// a sine: eight waves, so that two operators sound like four. All eight come
// from the sine itself, and can be written as two choices.
//   The curve: the sine s, or s * |s|, the same but narrower, with a third
//   harmonic and higher ones.
//   The cut: the whole cycle; its positive half, then silence; a whole cycle
//   squeezed in the first half, then silence; the same with its negative part
//   turned up, so two bumps, then silence.
// Waves 1, 3, 5, 7 are the four cuts of the sine, 2, 4, 6, 8 those of the
// narrow curve. A cut wave has even harmonics, and the last cut has a
// constant part too: used as a modulator that only moves the phase of the
// carrier, used as a carrier it must be blocked.
//
// No table is read, and each operator computes one sine: the cut changes the
// phase before the sine and the sign after it.
//
// Signal flow: modulator (wave, ratio, feedback) -> * index envelope
//              -> phase of the carrier (wave, ratio) -> DC blocker
//              -> amplitude envelope -> out
// Techniques: waves as a phase map and a gate instead of eight branches,
// phase accumulators with ma.frac, phase modulation in cycles, feedback of
// the average of two samples through ~, menus.

declare name "Eight-Wave FM Operator";
declare description "Two-operator FM voice whose operators choose among eight waves cut from a sine";
declare category "synthesizers/fm-and-pm";
declare tags "fm, phase modulation, operator, waveform, half sine, feedback, bass, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 110, 20, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

modulatorUI(x) = hgroup("[0]Modulator", x);
carrierUI(x)   = hgroup("[1]Carrier", x);

waveMenu(init) = nentry("[0]Wave [style:menu{'1 Sine':0;'2 Narrow':1;'3 Half sine':2;'4 Half narrow':3;'5 Short sine':4;'6 Short narrow':5;'7 Two bumps':6;'8 Two narrow bumps':7}]", init, 0, 7, 1) : int;

modWave   = modulatorUI(waveMenu(4));
modRatio  = modulatorUI(hslider("[1]Ratio", 1, 0.25, 12, 0.01));
index     = modulatorUI(hslider("[2]Index", 0.45, 0, 2, 0.001)) : si.smoo;    // in cycles
modDecay  = modulatorUI(hslider("[3]Decay [unit:s]", 0.6, 0.01, 5, 0.01));
feedback  = modulatorUI(hslider("[4]Feedback", 0.1, 0, 0.5, 0.001)) : si.smoo;
carWave   = carrierUI(waveMenu(0));
carRatio  = carrierUI(hslider("[1]Ratio", 1, 0.25, 12, 0.01));
release   = carrierUI(hslider("[2]Release [unit:s]", 0.25, 0.01, 5, 0.01));

// wave w (0..7) at phase p, in cycles, of any size or sign
wave(w, p) = curved * open
with {
    narrow = w % 2;
    cut = w / 2 : int;                       // 0 whole, 1 half, 2 short, 3 bumps
    q = ma.frac(p);
    open = (cut == 0) | (q < 0.5);           // silent in the second half
    s = sin(2 * ma.PI * q * (1 + (cut >= 2)));
    up = select2(cut == 3, s, abs(s));
    curved = select2(narrow, up, up * abs(up));
};

phase(f) = (+(f / ma.SR) : ma.frac) ~ _;

modulator = (operator ~ _) : *(index * en.adsr(0.002, modDecay, 0.25, release, gate))
with { operator(y) = wave(modWave, phase(freq * modRatio) + feedback * (y + y') / 2); };

carrier = wave(carWave, phase(freq * carRatio) + modulator);

// the gain leaves room for chords: four loud notes stay below 1
process = carrier : fi.dcblocker
        : *(gain * en.adsr(0.003, 1.5, 0.6, release, gate) * 0.2) <: _, _;
