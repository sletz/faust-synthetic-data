// Sine oscillator bench
// Six ways of making a sine wave, side by side, with a meter that shows how
// far each one is from the exact sine. One source is heard at a time; a
// checkbox lets you listen to the error itself, raised by 40 dB.
//
//   0  exact         sin(2 pi phase), one sin() call per sample
//   1  os.oscsin     65536-point sine table, index truncated (os.osc is an
//                    alias of it in the faust 2.98 libraries)
//   2  os.osccos     the same table idea for the cosine (measured against cos)
//   3  os.osci       65536-point table with linear interpolation
//   4  small table   64-point os.sinwaveform table, index truncated
//   5  small interp  the 64-point table, linearly interpolated by hand
//
// Cost and precision, roughly: the exact sine costs a sin() per sample and is
// the reference. The table oscillators cost one memory read; truncating the
// index of a 65536-point table leaves a peak error near -81 dB (2 pi / 65536),
// linear interpolation (two reads, one multiply) drops it to about -129 dB in
// single precision. A 64-point table shows the trade-off: truncated, its
// error is about -20 dB (2 pi / 64) and is heard as a buzz of harmonics;
// interpolated, it falls to about -59 dB ((2 pi / 64)^2 / 8). The coupled-form
// rotation oscillators os.oscrs and os.oscrc need no table (a 2x2 rotation,
// four multiplies per sample) but drift by rounding: faust 2.98 certifies them for only
// 30 seconds in single precision, so they are left out of this bench.
//
// Signal flow: os.phasor -> 6 sine generators -> selector -> level -> out
//              selected - reference -> peak error meter (dB)
// Techniques: os.phasor scaled to a table size, rdtable over
// os.sinwaveform, int() and ma.decimal to split a table position into index
// and fraction, ba.selectn, an error meter kept alive with attach.

declare name "Sine Oscillator Bench";
declare description "Compares exact, table, interpolated-table and small-table sine oscillators with an error meter";
declare category "synthesizers/oscillators";
declare tags "oscillator, sine, wavetable, rdtable, interpolation, precision, os.oscsin, os.osci";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

freq   = hslider("[0]Frequency [unit:Hz] [scale:log]", 440, 20, 8000, 0.01);
source = nentry("[1]Source [style:menu{'exact':0;'os.oscsin':1;'os.osccos':2;'os.osci':3;'64-point table':4;'64-point interpolated':5}]", 1, 0, 5, 1);
hearErr = checkbox("[2]Listen to the error (+40 dB)");
level  = hslider("[3]Level [unit:dB]", -18, -60, 0, 0.1) : ba.db2linear : si.smoo;

// the phase in [0, 1), shared by the reference and the hand-made tables
phase = os.phasor(1, freq);

// references: one call of sin or cos per sample
exactSin = sin(2 * ma.PI * phase);
exactCos = cos(2 * ma.PI * phase);

// a small table, read by hand: N points of one sine cycle
N = 64;
smallTable(i) = rdtable(N + 1, os.sinwaveform(N), i);   // point N = point 0: no wrap needed
pos = os.phasor(N, freq);                              // table position in [0, N)
smallTrunc  = smallTable(int(pos));
smallInterp = s0 + ma.decimal(pos) * (s1 - s0)
with {
    s0 = smallTable(int(pos));
    s1 = smallTable(int(pos) + 1);
};

// each source with the reference it is measured against
sources   = exactSin, os.oscsin(freq), os.osccos(freq), os.osci(freq), smallTrunc, smallInterp;
reference = exactSin, exactSin, exactCos, exactSin, exactSin, exactSin;

signal = sources : ba.selectn(6, source);
error  = signal - (reference : ba.selectn(6, source));

// peak error in dB, held and slowly released
errMeter = abs(error) : max ~ *(ba.tau2pole(0.042)) : max(1e-8) : ba.linear2db
         : hbargraph("[4]Peak error [unit:dB]", -160, 0);

out = select2(hearErr, signal, error * 100) : max(-1) : min(1);

process = attach(out, errMeter) * level;
