// Choir
// Each note is sung by five singers: five sawtooth sources slightly detuned
// from one another, each with its own vibrato rate and depth, as no two
// singers vibrate together. The singers are spread across the stereo field,
// and each side goes through a five-formant vowel filter. The detuning and
// the unsynchronized vibratos give the chorus effect of a real section.
//
// Signal flow: freq -> 5 singers (detune + own vibrato -> sawtooth)
//              -> weighted to left and right -> 2 formant filter banks
//              -> * envelope -> tanh -> stereo output
// Techniques: par over the singers with per-singer constants read by
// ba.take, os.sawtooth, os.osc vibratos with fixed phase offsets,
// pm.formantFilterbankBP (five band-pass formants, vowel interpolation),
// en.adsr with slow attack and release.

declare name "Choir";
declare description "Five-singer choir per note: detuned sawtooth voices with independent vibratos through stereo formant filters";
declare category "synthesizers/voice-and-formant";
declare tags "choir, voice, formant, vowel, ensemble, detune, vibrato, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:6]";

import("stdfaust.lib");

freq   = hslider("freq [unit:Hz]", 196, 50, 1000, 0.01);
gain   = hslider("gain", 0.6, 0, 1, 0.01);
gate   = button("gate");
voiceType = nentry("[0]Section [style:menu{'Alto':0;'Bass':1;'Countertenor':2;'Soprano':3;'Tenor':4}]", 0, 0, 4, 1);
vowel  = hslider("[1]Vowel [style:knob]", 3, 0, 4, 0.01) : si.smoo;   // a e i o u
detune = hslider("[2]Detune [unit:cent]", 10, 0, 40, 0.1);
vibrato = hslider("[3]Vibrato [unit:cent]", 25, 0, 80, 0.1);
width  = hslider("[4]Stereo Width", 0.8, 0, 1, 0.01);

N = 5;   // singers per note

// per-singer constants
spread   = (-1.0, -0.45, 0.0, 0.5, 1.0);   // detune and stereo position
vibRates = (5.1, 5.7, 4.8, 6.1, 5.4);      // Hz
vibPhase = (0.0, 0.3, 0.6, 0.15, 0.8);     // cycles

cents2ratio(c) = pow(2, c / 1200);

singer(i) = os.sawtooth(freq * cents2ratio(detune * s + vibrato * vib))
with {
    s = ba.take(i + 1, spread);
    // sine vibrato with its own rate and starting phase
    vib = sin(2 * ma.PI * (os.lf_sawpos(ba.take(i + 1, vibRates)) + ba.take(i + 1, vibPhase)));
};

// each singer goes to the left and right buses according to its position
place(i) = _ <: *(0.5 - 0.5 * p), *(0.5 + 0.5 * p)
with { p = width * ba.take(i + 1, spread); };

section = par(i, N, singer(i) : place(i)) :> _, _;

envelope = en.adsr(0.25, 0.2, 0.9, 0.8, gate) * gain;

// the formant bank is not normalized, hence the small gain and the limiter
mouth = pm.formantFilterbankBP(voiceType, vowel, freq) : *(0.05 * envelope) : ma.tanh;

// the gain leaves room for chords: four loud notes stay below 1
process = section : mouth, mouth : *(0.5), *(0.5);
