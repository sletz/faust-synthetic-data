// Whisper
// Two invented whisperers, one on each side, murmuring syllables that mean
// nothing. Whispered speech has no pitch: the source is breath noise, and
// only the formants of the vocal tract give it its vowels. Each whisperer
// speaks syllables at a slightly different rate; at each syllable it picks
// a random vowel (the formants glide towards it), may stay silent, and adds
// a hiss of sibilance on top.
//
// Signal flow: syllable clock -> random vowel target (held) -> smoothed
//              -> 3 formant frequencies; noise -> 3 band-pass filters
//              + high hiss -> * syllable envelope -> tanh -> left / right
// Techniques: fi.svf.bp as formant filters with Q = frequency / bandwidth
// (normalized by 1/Q),
// formant tables of female vowels after Peterson and Barney (1952) read with
// ba.selectn and interpolated, os.lf_imptrain as syllable clock, ba.latch on
// no.noises for the random choices, en.ar per syllable, a parameterized
// whisperer(k) instantiated twice.

declare name "Whisper";
declare description "Two random whisperers: breath noise through gliding vowel formants, syllable by syllable";
declare category "synthesizers/voice-and-formant";
declare tags "whisper, voice, formant, noise, vowel, speech, generative, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate      = hslider("[0]Syllable Rate [unit:Hz]", 3.5, 0.5, 8, 0.01);
pauses    = hslider("[1]Pauses", 0.25, 0, 0.9, 0.01);
glide     = hslider("[2]Vowel Glide [unit:ms]", 60, 5, 300, 1) / 1000;
sibilance = hslider("[3]Sibilance", 0.3, 0, 1, 0.01);
level     = hslider("[4]Level", 0.7, 0, 1, 0.01) : si.smoo;

// formant frequencies (Hz) of the vowels a, e, i, o, u (female voice)
F1 = (850, 610, 310, 590, 370);
F2 = (1220, 2330, 2790, 920, 950);
F3 = (2810, 2990, 3310, 2710, 2670);

lookup(table, v) = lo + (hi - lo) * (v - i)
with {
    i = int(v);
    lo = table : ba.selectn(5, i);
    hi = table : ba.selectn(5, min(i + 1, 4));
};

// fi.svf.bp peaks at Q: divide by Q for unit gain at the formant frequency
formant(f, bw, g) = fi.svf.bp(f, q) : *(g / q) with { q = f / bw; };

whisperer(k) = breath <: formant(lookup(F1, vowel), 200, 1.0),
                         formant(lookup(F2, vowel), 250, 0.7),
                         formant(lookup(F3, vowel), 300, 0.4),
                         hiss
             :> *(envelope)
with {
    breath = no.noises(6, 3 * k);
    random(j) = no.noises(6, 3 * k + j) * 0.5 + 0.5 : ba.latch(syllable);  // 0 to 1

    syllable = os.lf_imptrain(rate * (1 + 0.13 * k));   // one impulse per syllable
    spoken = random(1) > pauses;
    vowel = random(2) * 4 : si.smooth(ba.tau2pole(glide));
    hiss = breath : fi.highpass(2, 4500) : *(sibilance * 0.15 * (random(1) > 0.7));
    envelope = en.ar(0.03, 0.6 / rate, syllable * spoken);
};

process = whisperer(0), whisperer(1) : par(c, 2, *(level * 2) : ma.tanh);
