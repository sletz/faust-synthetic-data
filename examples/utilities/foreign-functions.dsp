// Foreign C functions: an FM spectrum built from Bessel functions
// Frequency modulation of a sine carrier by a sine modulator,
//   sin(2 pi fc t + I sin(2 pi fm t)),
// has a known spectrum (the Jacobi-Anger expansion): a partial at
// fc + n fm for every integer n, of amplitude J_n(I), the Bessel function
// of the first kind of order n. The Faust libraries have no Bessel
// function, but the C library does (jn in <math.h>), and a Faust program
// can call it with `ffunction`. Here 25 partials (n = -12..12) are added
// with their Bessel amplitudes: the result is the FM sound, minus the
// partials that would alias above the Nyquist frequency, which an additive
// synthesizer can simply leave out. A switch plays plain FM for comparison.
//
// The three foreign constructs of the language:
//   ffunction(float jn(int, float), <math.h>, "")
//     a C function: its prototype (return type, name, argument types), the
//     header to #include, and a library to link ("" here). A prototype may
//     give up to four names, one per precision, as in
//     `float erff|erf|erfl(float)`: float, double, long double (and fixed
//     point). Here one name serves every precision, because jnf does not
//     exist on every system (macOS has none) and C++ converts a float
//     argument to double. A foreign function with arguments is taken as
//     pure: it is called only when its arguments change, so J_n(I) is
//     computed at control rate, not at every sample.
//   fconstant(int fSamplingFreq, <math.h>)
//     a C value fixed at initialization: here the sampling rate field of the
//     generated class (what ma.SR reads, clamped).
//   fvariable(int count, <math.h>)
//     a C value that may change at every block: here the `count` argument
//     of compute(), the number of frames of the current block.
// Foreign code needs a backend that can call C: C, C++ and LLVM. The Web
// (WebAssembly) and other sandboxed targets refuse it. faustprobe (the
// Cranelift JIT) runs this program because it knows the libm functions
// (jn, erf, cbrt, hypot...) and the fSamplingFreq and count fields, but
// not other symbols (M_PI, RAND_MAX, rand()): those compile only with
// `faust -lang cpp` or `-lang c`.
//
// Signal flow: carrier and modulator phases -> 25 partials sin(2 pi (phC + n phM))
//              x J_n(I) (0 above Nyquist) -> sum -> level; or direct FM
// Techniques: ffunction, fconstant, fvariable, par over the partials with
// the symmetry J_-n = (-1)^n J_n, phase accumulators written with ~,
// attach + bargraphs to display the Bessel amplitudes and the block size.

declare name "Foreign Functions";
declare description "FM spectrum synthesized additively with the C library's Bessel functions, via ffunction, fconstant and fvariable";
declare category "utilities";
declare tags "ffunction, fconstant, fvariable, bessel, fm, additive, foreign function, c";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// ---------------- the foreign definitions
besselJ   = ffunction(float jn(int, float), <math.h>, "");       // J_n(x)
srate     = fconstant(int fSamplingFreq, <math.h>);               // Hz
blockSize = fvariable(int count, <math.h>);                       // frames

// ---------------- controls
fc    = hslider("[0]Carrier [unit:Hz] [scale:log]", 220, 30, 2000, 0.1) : si.smoo;
ratio = hslider("[1]Modulator ratio", 1.5, 0.25, 4, 0.01) : si.smoo;
index = hslider("[2]Modulation index", 2.5, 0, 8, 0.01) : si.smoo;
level = hslider("[3]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;
direct = checkbox("[4]Plain FM [tooltip:direct FM, whose partials above Nyquist alias]");

fm = fc * ratio;
K = 12;                                  // sideband pairs: n = -K..K

// a phase in [0, 1) advancing by f / SR per sample
phase(f) = (+(f / srate) : wrap) ~ _ with { wrap(x) = x - floor(x); };
phC = phase(fc);
phM = phase(fm);

// amplitude of partial n: J_|n|(I), with J_-n = (-1)^n J_n
amp(n) = besselJ(abs(n), index) * ba.if((n < 0) & (abs(n) % 2 == 1), -1, 1);

// partial n, muted when its frequency is above Nyquist
partial(n) = sin(2 * ma.PI * (phC + n * phM)) * amp(n) * (abs(fc + n * fm) < srate / 2);

additive = sum(i, 2 * K + 1, partial(i - K));
plainFM  = sin(2 * ma.PI * phC + index * sin(2 * ma.PI * phM));

// displays: the first Bessel amplitudes and the host's block size
display(x) = x
    : attach(_, par(n, 5, amp(n) : vbargraph("h:[5]Bessel amplitudes/J%n", -1, 1)) :> _)
    : attach(_, blockSize : hbargraph("[6]Block size [unit:frames]", 0, 8192));

process = select2(direct, additive, plainFM) * level : display;
