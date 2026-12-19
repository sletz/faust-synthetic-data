// Chebyshev harmonic exciter
// An exciter adds new harmonics to the top of a mix, to make it brighter
// without simply boosting the treble. This one uses Chebyshev polynomials:
// T_k(cos t) = cos(k t), so a full-scale sine fed into T_k comes out as its
// k-th harmonic, with nothing else. A weighted sum of T_2 ... T_5 therefore
// draws an exact harmonic recipe on a sine.
//
// Real signals are not full-scale sines, so the band to excite (the treble
// above the Frequency control) is first divided by its own envelope, which
// brings it near +-1, then passed through the polynomials, then multiplied by
// the envelope again: the generated harmonics follow the level of the band.
// The new harmonics are high-passed again (to remove the DC and the
// low products of the even polynomials) and added to the dry signal.
//
// Signal flow (each channel): input -> high-pass -> / envelope -> clamp
//   -> sum of h_k T_k -> * envelope -> high-pass -> * amount -> + dry
// Techniques: the polynomials are defined by their recurrence
// T_k = 2 x T_(k-1) - T_(k-2) with pattern matching, sum(k, ...) mixes them,
// an.amp_follower_ar is the envelope follower, fi.highpass the filters.

declare name "Chebyshev Exciter";
declare description "Stereo harmonic exciter drawing harmonics 2 to 5 with Chebyshev polynomials on the treble band";
declare category "effects/distortion";
declare tags "exciter, harmonics, chebyshev, waveshaper, enhancer, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

freq   = hslider("[0]Frequency [unit:Hz] [scale:log]", 3000, 800, 10000, 1) : si.smoo;
amount = hslider("[1]Amount [unit:dB]", -12, -40, 0, 0.1) : ba.db2linear : si.smoo;
harmonic(k) = hslider("[2]Harmonics/h%k", init(k), 0, 1, 0.01) : si.smoo
with {
    init(2) = 0.6;   // octave: warm
    init(3) = 0.4;   // twelfth: edgy
    init(4) = 0.2;
    init(5) = 0.1;
};

// Chebyshev polynomial of the first kind, by recurrence
cheby(0, x) = 1;
cheby(1, x) = x;
cheby(k, x) = 2 * x * cheby(k - 1, x) - cheby(k - 2, x);

// Harmonics 2 to 5, weighted and normalized by the sum of the weights
recipe(x) = sum(i, 4, harmonic(i + 2) * cheby(i + 2, x)) / (sum(i, 4, harmonic(i + 2)) + 0.01);

exciter(x) = band / (env + 1e-4) : max(-1) : min(1) : recipe : *(env) : fi.highpass(2, freq)
with {
    band = x : fi.highpass(2, freq);
    env  = band : an.amp_follower_ar(0.002, 0.05);
};

channel(x) = (x + amount * exciter(x)) * 0.7;

process = par(i, 2, channel);
