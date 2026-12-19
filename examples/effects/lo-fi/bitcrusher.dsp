// Bitcrusher with dither
// Reduces the amplitude resolution of the signal to a few bits, the grainy
// sound of early digital audio and of cheap converters. The bit depth is a
// continuous control (fractional depths move smoothly between the steps).
// Quantization error is correlated with the signal: on quiet passages it
// becomes a buzzy distortion that follows the notes. Dither, a small noise
// added before rounding, decorrelates it: the distortion turns into a steady
// hiss. Three dither modes are offered: none, rectangular (one uniform
// noise, 1 LSB peak to peak) and triangular (the sum of two uniform noises,
// 2 LSB peak to peak, which also makes the noise power independent of the
// signal). A mix control blends the crushed signal with the dry one.
//
// Signal flow (each channel): input -> * drive -> + dither -> round to the
//   grid of 2^bits levels -> clamp to [-1, 1] -> mix -> output
// Techniques: written from primitives: the grid step is 2 / 2^bits, rounding
// is floor(x / step + 0.5) * step; the noises come from no.noises, four
// decorrelated generators, two per channel; ba.selectn picks the dither.

declare name "Bitcrusher";
declare description "Stereo bit depth reducer with continuous bit depth and none, RPDF or TPDF dither";
declare category "effects/lo-fi";
declare tags "bitcrusher, quantization, dither, tpdf, lo-fi, bit depth, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

bits   = hslider("[0]Bits", 6, 1, 16, 0.01) : si.smoo;
dither = nentry("[1]Dither [style:menu{'none':0;'rectangular':1;'triangular':2}]", 0, 0, 2, 1);
drive  = hslider("[2]Drive [unit:dB]", 0, -12, 12, 0.1) : ba.db2linear : si.smoo;
mix    = hslider("[3]Mix", 1, 0, 1, 0.01) : si.smoo;
level  = hslider("[4]Level [unit:dB]", -3, -30, 0, 0.1) : ba.db2linear : si.smoo;

step = 2 / pow(2, bits); // distance between two levels (1 LSB)

// Dither noise in LSB for channel c: no.noises gives uniform noise in [-1, 1]
ditherNoise(c) = 0, rpdf, tpdf : ba.selectn(3, dither)
with {
    u(k) = no.noises(4, 2 * c + k) * 0.5;   // uniform, 1 LSB peak to peak
    rpdf = u(0);
    tpdf = u(0) + u(1);
};

quantize(c, x) = floor((x + ditherNoise(c) * step) / step + 0.5) * step
               : max(-1) : min(1);

channel(c, x) = (x * (1 - mix) + quantize(c, x * drive) * mix) * level;

process = par(c, 2, channel(c));
