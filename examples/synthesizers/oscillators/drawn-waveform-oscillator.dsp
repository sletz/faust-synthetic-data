// Drawn waveform oscillator
// Three single-cycle waveforms written out by hand as 32 numbers each, the
// way a "draw your own wave" synthesizer stores them, and an oscillator that
// reads them with linear interpolation and morphs from one to the next. The
// first wave is a soft, organ-like shape (harmonics 1 to 4), the second a
// hollow, clarinet-like one (odd harmonics only), the third a nasal, vocal
// one (strong 4th to 6th harmonics). A slow LFO can move the morph.
//
// Signal flow: freq -> os.phasor (32-point position) -> index + fraction
//              -> 3 x (two rdtable reads of a waveform{} table, interpolated)
//              -> morph (crossfade A-B-C) -> ADSR -> out
// Techniques: the waveform{} primitive as the content of rdtable, os.phasor
// scaled to the table size, int() and ma.decimal for the index and the
// fraction, the next index wrapped with %, a piecewise-linear crossfade over
// three sources. The tables hold few harmonics, so 32 points are enough and
// the interpolation keeps the images of the table rate low.

declare name "Drawn Waveform Oscillator";
declare description "Polyphonic oscillator reading three hand-written 32-point waveform{} tables with interpolation and morphing";
declare category "synthesizers/oscillators";
declare tags "wavetable, waveform, rdtable, interpolation, morph, single cycle, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

morph    = hslider("[0]Morph [tooltip:0 organ, 1 clarinet, 2 vocal]", 0.6, 0, 2, 0.01) : si.smoo;
lfoDepth = hslider("[1]Morph LFO Depth", 0.3, 0, 1, 0.01) : si.smoo;
lfoRate  = hslider("[2]Morph LFO Rate [unit:Hz]", 0.25, 0.01, 8, 0.01);
attack   = hslider("[3]Attack [unit:s]", 0.02, 0.001, 2, 0.001);
release  = hslider("[4]Release [unit:s]", 0.4, 0.01, 4, 0.01);

// one cycle of each wave, 32 points, drawn by hand (peak 1, zero mean)
organ = waveform{0.00,0.48,0.84,1.00,0.98,0.83,0.66,0.54,0.48,0.47,0.45,0.39,0.29,0.17,0.07,0.02,
                 0.00,-0.02,-0.07,-0.17,-0.29,-0.39,-0.45,-0.47,-0.48,-0.54,-0.66,-0.83,-0.98,-1.00,-0.84,-0.48};
clarinet = waveform{0.00,0.79,1.00,0.72,0.48,0.50,0.55,0.47,0.39,0.47,0.55,0.50,0.48,0.72,1.00,0.79,
                    0.00,-0.79,-1.00,-0.72,-0.48,-0.50,-0.55,-0.47,-0.39,-0.47,-0.55,-0.50,-0.48,-0.72,-1.00,-0.79};
vocal = waveform{0.52,1.00,0.64,-0.19,-0.69,-0.41,0.32,0.78,0.61,0.13,-0.10,0.08,0.34,0.29,-0.05,-0.30,
                 -0.20,0.13,0.32,0.19,-0.15,-0.45,-0.56,-0.50,-0.28,0.05,0.34,0.31,-0.15,-0.75,-0.92,-0.37};

N = 32;

// position in the table, split into an index and a fraction
pos  = os.phasor(N, freq);
i0   = int(pos);
i1   = (i0 + 1) % N;          // the point after the last one is the first one
frac = ma.decimal(pos);

// read a waveform{} table at the current position, linearly interpolated;
// a waveform{} has two outputs, its size and its content, which feed rdtable
readWave(w) = a + frac * (b - a)
with {
    a = rdtable(w, i0);
    b = rdtable(w, i1);
};

// morph position in [0, 2]: 0 -> organ, 1 -> clarinet, 2 -> vocal
m = morph + lfoDepth * os.osc(lfoRate) : max(0) : min(2);
wA = max(0, 1 - m);              // organ weight
wB = 1 - abs(m - 1);             // clarinet weight
wC = max(0, m - 1);              // vocal weight

osc = wA * readWave(organ) + wB * readWave(clarinet) + wC * readWave(vocal);

// the gain leaves room for chords: four loud notes stay below 1
process = osc * en.adsr(attack, 0.2, 0.8, release, gate) * gain * 0.24 <: _, _;
