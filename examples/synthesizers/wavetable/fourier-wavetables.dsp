// Fourier wavetables
// Four single-cycle wavetables computed once, when the program starts, from
// their Fourier series: a sine, and a sawtooth, a square and a triangle made
// of their first 32 harmonics. Since each table holds only a limited number
// of harmonics, the waves are band-limited: no aliasing up to about 680 Hz
// at 44.1 kHz (the 32nd harmonic then reaches the Nyquist frequency). The
// oscillator reads the selected table with a phasor and interpolates
// linearly between neighbouring samples.
//
// Signal flow: init: ba.time -> Fourier sums -> 4 rdtables
//              run: freq -> phasor -> table read with linear interpolation
//              -> shape selector -> ADSR -> gain
// Techniques: rdtable(size, init, index) whose content is the init signal
// over its first `size` samples (here sums written with sum(k, K, ...) of
// sines of the table index ba.time); hand-written linear interpolation
// between two reads of the same table; ba.selectn between the four tables.

declare name "Fourier Wavetables";
declare description "Sine, saw, square and triangle wavetables built at init from Fourier sums, read with linear interpolation";
declare category "synthesizers/wavetable";
declare tags "wavetable, rdtable, fourier series, band-limited, interpolation, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

shape   = nentry("[0]Shape [style:menu{'Sine':0;'Saw':1;'Square':2;'Triangle':3}]", 1, 0, 3, 1);
attack  = hslider("[1]Attack [unit:s]", 0.01, 0.001, 4, 0.001);
release = hslider("[2]Release [unit:s]", 0.3, 0.01, 6, 0.01);

S = 2048;   // samples per table
K = 32;     // harmonics in the saw; odd harmonics up to K in square and triangle
twoPi = 2 * ma.PI;

// table contents as functions of the sample index i (0 .. S-1)
x(i) = float(i) / S;
sineWave(i)     = sin(twoPi * x(i));
sawWave(i)      = 0.55 * sum(k, K, sin(twoPi * (k + 1) * x(i)) / (k + 1));
squareWave(i)   = 1.05 * sum(k, K / 2, sin(twoPi * (2 * k + 1) * x(i)) / (2 * k + 1));
triangleWave(i) = 0.8 * sum(k, K / 2, (1 - 2 * (k % 2)) * sin(twoPi * (2 * k + 1) * x(i)) / ((2 * k + 1) ^ 2));

// read a table at a phase in [0, 1) with linear interpolation
readTable(wave, phase) = a + frac * (b - a)
with {
    pos  = phase * S;
    i0   = int(pos);
    i1   = (i0 + 1) % S;
    frac = pos - i0;
    a = rdtable(S, wave(ba.time), i0);
    b = rdtable(S, wave(ba.time), i1);
};

phase = (+(freq / ma.SR) : ma.frac) ~ _;

osc = ba.selectn(4, int(shape),
                 readTable(sineWave, phase), readTable(sawWave, phase),
                 readTable(squareWave, phase), readTable(triangleWave, phase));

process = osc * en.adsr(attack, 0.2, 0.8, release, gate) * gain * 0.25;
