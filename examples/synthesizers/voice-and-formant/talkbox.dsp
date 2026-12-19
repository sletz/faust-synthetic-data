// Talkbox
// A talkbox-like effect: the input (a synth, a guitar) is shaped by the
// formants of a vowel, as if it were played through a mouth. The mouth
// position runs along the vowels u, o, a, e, i, from closed to open; it is
// set by hand, opened by the loudness of the input (louder playing opens
// the mouth, as in a "wah-wow" talkbox line), and moved by an optional LFO.
// A little drive before the filters brings out the upper harmonics that the
// formants need to work on.
//
// Signal flow: input -> drive -> 4 parallel formant band-pass filters
//              (frequencies interpolated along u-o-a-e-i) -> sum -> mix
//              mouth = manual + envelope follower + LFO
// Techniques: fi.resonbp normalized by 1/Q, formant tables read with
// ba.selectn and interpolated, an.amp_follower_ar for the input level,
// os.osc as LFO, ma.tanh drive, si.interpolate for the dry/wet mix.

declare name "Talkbox";
declare description "Talkbox-style formant filter whose vowel follows a knob, the input level and an LFO";
declare category "synthesizers/voice-and-formant";
declare tags "talkbox, formant, vowel, filter, envelope follower, wah, effect";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

mouth    = hslider("[0]Mouth", 1, 0, 4, 0.01) : si.smoo;          // u o a e i
follow   = hslider("[1]Envelope Amount", 2.5, 0, 4, 0.01);
lfoRate  = hslider("[2]LFO Rate [unit:Hz]", 0.5, 0.05, 8, 0.01);
lfoDepth = hslider("[3]LFO Depth", 0, 0, 2, 0.01) : si.smoo;
drive    = hslider("[4]Drive", 2, 1, 10, 0.01);
mix      = hslider("[5]Mix", 1, 0, 1, 0.01) : si.smoo;

// formant frequencies (Hz) and gains, vowels ordered from closed to open
F1 = (300, 570, 730, 530, 270);       // u o a e i
F2 = (870, 840, 1090, 1840, 2290);
F3 = (2240, 2410, 2440, 2480, 3010);
F4 = (3300, 3300, 3400, 3500, 3600);

at(table, v) = lo + (hi - lo) * (v - i)
with {
    i = int(v);
    lo = table : ba.selectn(5, i);
    hi = table : ba.selectn(5, min(i + 1, 4));
};

// a formant with unit gain at its center: fi.resonbp peaks at gain * Q
formant(f, bw) = fi.resonbp(f, q, 1 / q) with { q = f / bw; };

vocalTract(v) = _ <: formant(at(F1, v), 90) * 1.0,
                     formant(at(F2, v), 110) * 0.6,
                     formant(at(F3, v), 150) * 0.35,
                     formant(at(F4, v), 200) * 0.2 :> _;

talk(x) = x : saturate : vocalTract(position) : *(1.5)
with {
    level = x : an.amp_follower_ar(0.01, 0.15);
    lfo = 0.5 + 0.5 * os.osc(lfoRate);
    position = mouth + follow * min(level * 2, 1) + lfoDepth * lfo : max(0) : min(4);
    saturate(s) = ma.tanh(drive * s) / ma.tanh(drive);
};

process = _ <: _, talk : si.interpolate(mix) : ma.tanh;
