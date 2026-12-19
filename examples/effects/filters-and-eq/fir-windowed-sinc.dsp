// Windowed-sinc FIR filter
// A linear-phase low-pass or high-pass FIR filter whose 63 coefficients are
// computed inside the program from the cutoff control, by the window method:
// the ideal low-pass impulse response (a sinc) is cut to 63 taps and shaped
// by a Blackman window, which trades a wider transition band for stopband
// rejection near -74 dB. The high-pass is obtained by spectral inversion:
// a unit impulse at the center tap minus the low-pass. Every frequency is
// delayed by the same 31 samples, so transients keep their shape.
//
// Signal flow: cutoff -> 63 coefficients (sinc x window, normalized to unit
//              DC gain) -> fi.fir;  input -> fi.fir -> output level -> output
// Techniques: fi.fir fed with a parallel bank of coefficient signals built
// with par(i, N, ...), pattern matching on the tap offset to give the center
// tap its limit value (no 0/0), the Blackman window, a sum() for the DC
// normalization, spectral inversion for the high-pass.
// Reference: the window method of FIR design, e.g. Oppenheim and Schafer,
// "Discrete-Time Signal Processing", section 7.5.

declare name "Windowed-Sinc FIR";
declare description "63-tap linear-phase low-pass or high-pass FIR, coefficients computed in Faust with a Blackman window";
declare category "effects/filters-and-eq";
declare tags "fir, windowed sinc, linear phase, blackman, lowpass, highpass, pattern matching";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 63;              // number of taps (odd, so that there is a center tap)
M = (N - 1) / 2;     // center tap, also the delay in samples

cutoff = hslider("[0]Cutoff [unit:Hz] [scale:log]", 2000, 100, 12000, 1) : si.smoo;
mode   = nentry("[1]Mode [style:menu{'Low-pass':0;'High-pass':1}]", 0, 0, 1, 1);
level  = hslider("[2]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

fn = cutoff / ma.SR;   // cutoff as a fraction of the sample rate

// ideal low-pass impulse response at offset k from the center:
// sin(2 pi fn k) / (pi k), whose limit at k = 0 is 2 fn
ideal(0) = 2 * fn;
ideal(k) = sin(2 * ma.PI * fn * k) / (ma.PI * k);

// Blackman window over the N taps
blackman(i) = 0.42 - 0.5 * cos(2 * ma.PI * i / (N - 1)) + 0.08 * cos(4 * ma.PI * i / (N - 1));

raw(i) = ideal(i - M) * blackman(i);
dcGain = sum(i, N, raw(i));        // close to 1; dividing makes it exact

lowTap(i) = raw(i) / dcGain;

// spectral inversion: delta at the center minus the low-pass
highTap(i) = (i == M) - lowTap(i);

tap(i) = select2(mode, lowTap(i), highTap(i));

process = fi.fir(par(i, N, tap(i))) : *(level);
