// Band-limited wavetable with one table per octave (mipmapping)
// A single wavetable cannot be band-limited for every pitch: a sawtooth
// with enough harmonics to sound full on a bass note aliases on a high
// note. The usual cure, borrowed from texture mipmapping in graphics, is to
// store one version of the wave per octave, each with only the harmonics
// that stay below the Nyquist frequency in that octave, and to read the
// version that matches the played pitch. Here ten octave tables of a
// sawtooth (or a square) are computed at start-up, from 27.5 Hz upward;
// the oscillator crossfades between the two tables around its pitch, so
// that the timbre does not jump from one octave to the next.
//
// Signal flow: init: 10 frames: Fourier sum limited to the harmonics below
//              a fixed ceiling for that octave -> rdtable
//              run: freq -> octave = log2(freq / 27.5) -> two neighbouring
//              frames read at the same phase -> crossfade -> ADSR -> gain
// Techniques: rdtable with frames addressed by octave * size + index; the
// harmonic count of each frame computed at init time (and masked inside
// sum(k, K, ...)); log2 of the pitch to pick and crossfade frames; linear
// interpolation in phase; select2 between two wave families.

declare name "Mipmapped Wavetable";
declare description "Per-octave band-limited saw and square wavetables with crossfade between octave tables to avoid aliasing";
declare category "synthesizers/wavetable";
declare tags "wavetable, mipmap, anti-aliasing, band-limited, rdtable, fourier series, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 8000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

family  = nentry("[0]Wave [style:menu{'Saw':0;'Square':1}]", 0, 0, 1, 1);
release = hslider("[1]Release [unit:s]", 0.3, 0.01, 6, 0.01);

S = 1024;           // samples per frame (holds up to 511 harmonics)
O = 10;             // octave frames, from 27.5 Hz to 28 kHz
K = 320;            // most harmonics in a frame (the lowest octave)
base = 27.5;        // lowest frequency of octave 0
ceiling = 18000;    // no harmonic above this, at the top of each octave
twoPi = 2 * ma.PI;

// harmonics allowed in octave o: the highest note of the octave is
// base * 2^(o+1), and its harmonics must stay below `ceiling`
harmonics(o) = min(K, int(ceiling / (base * 2 ^ (o + 1))));

// one table sample: octave frame o, position x, for a wave family
frame(odd, i) = sum(k, K, mask(k + 1) * sin(twoPi * (k + 1) * x) / (k + 1)) * scale
with {
    o = int(i / S);
    x = float(i % S) / S;
    mask(k) = (k <= harmonics(o)) * ba.if(odd, k % 2, 1);   // square: odd only
    scale = ba.if(odd, 1.1, 0.55);
};

sawTable(idx)    = rdtable(O * S, frame(0, ba.time), idx);
squareTable(idx) = rdtable(O * S, frame(1, ba.time), idx);

readOctave(table, o, phase) = a + v * (b - a)
with {
    pos = phase * S; i0 = int(pos); v = pos - i0;
    a = table(o * S + i0);
    b = table(o * S + (i0 + 1) % S);
};

phase = (+(freq / ma.SR) : ma.frac) ~ _;

// fractional octave of the pitch; both frames of the pair are free of
// aliasing: frame o0 is band-limited for the top of its octave, and frame
// o0 + 1 holds even fewer harmonics
octave = log(freq / base) / log(2) : max(0) : min(O - 1.001);
o0 = int(octave);
t  = octave - o0;

mipmap(table) = (1 - t) * readOctave(table, o0, phase)
              + t * readOctave(table, min(o0 + 1, O - 1), phase);

osc = select2(family, mipmap(sawTable), mipmap(squareTable));

process = osc * en.adsr(0.005, 0.2, 0.8, release, gate) * gain * 0.25;
