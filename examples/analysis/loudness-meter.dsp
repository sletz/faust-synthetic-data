// K-weighted loudness meter (momentary and short-term LUFS)
// Measures loudness as ITU-R BS.1770 and EBU R 128 define it. Each channel
// goes through the K-weighting filter (a high shelf of about +4 dB above
// 1.5 kHz that models the head, then a high-pass near 38 Hz), is squared and
// averaged in 100 ms blocks. The momentary loudness is the mean of the last
// 4 blocks (400 ms), the short-term loudness the mean of the last 30 blocks
// (3 s); both are updated ten times per second, like a broadcast meter.
// Loudness = -0.691 + 10 log10(sum over channels of the mean squares).
// The audio passes through unchanged (2 -> 2).
//
// Signal flow: L, R -> K-weighting (shelf, high-pass) -> square
//              -> 100 ms block means -> sum of the last 4 / 30 blocks
//              -> LUFS -> bargraphs
// Techniques: the two biquads of BS.1770 written from their analog
// parameters (f0, Q, gain) through the bilinear transform with
// pre-warping, so they are exact at any sample rate; block integration with
// an accumulator reset by a sample counter (no drift, unlike a running sum);
// ba.sAndH to hold each block's mean; taps @(k * block) on the held signal
// to reach the previous blocks; sum over the taps; attach for the meters.

declare name "Loudness Meter";
declare description "BS.1770 K-weighted momentary and short-term loudness meter in LUFS, stereo pass-through";
declare category "analysis";
declare tags "loudness, lufs, bs.1770, ebu r128, k-weighting, meter, bargraph";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// generic biquad: y = b0 x + b1 x' + b2 x'' - a1 y' - a2 y''
biquad(b0, b1, b2, a1, a2) = fir : + ~ iir
with {
    fir(x) = b0 * x + b1 * x' + b2 * x'';
    iir(y) = 0 - a1 * y - a2 * y';  // y is already one sample late here
};

// Stage 1 of K-weighting: high shelf (f0 = 1681.97 Hz, +4.0 dB, Q = 0.7072)
shelf = biquad(b0, b1, b2, a1, a2)
with {
    k  = tan(ma.PI * 1681.974450955533 / ma.SR);
    q  = 0.7071752369554196;
    vh = 10 ^ (3.999843853973347 / 20);
    vb = vh ^ 0.4996667741545416;
    a0 = 1 + k / q + k * k;
    b0 = (vh + vb * k / q + k * k) / a0;
    b1 = 2 * (k * k - vh) / a0;
    b2 = (vh - vb * k / q + k * k) / a0;
    a1 = 2 * (k * k - 1) / a0;
    a2 = (1 - k / q + k * k) / a0;
};

// Stage 2: the "RLB" high-pass (f0 = 38.14 Hz, Q = 0.5003)
rlbHighpass = biquad(1, -2, 1, a1, a2)
with {
    k  = tan(ma.PI * 38.13547087602444 / ma.SR);
    q  = 0.5003270373238773;
    a0 = 1 + k / q + k * k;
    a1 = 2 * (k * k - 1) / a0;
    a2 = (1 - k / q + k * k) / a0;
};

kWeighting = shelf : rlbHighpass;

// 100 ms blocks
blockLen = int(0.1 * ma.SR);
phase = (+(1) : %(blockLen)) ~ _;   // 1, 2, ..., blockLen - 1, 0, 1, ...
blockEnd = phase == 0;

// mean square of the current block, held until the next block ends
blockMeanSquare = ^(2) : (+ ~ *(1 - blockEnd')) : /(blockLen) : ba.sAndH(blockEnd);

// mean over the last n blocks: taps one block apart on the held signal
lastBlocks(n) = _ <: sum(k, n, @(k * blockLen)) : /(n);

toLufs(ms) = max(-70, -0.691 + 10 * log10(max(ms, 1e-12)));

// the K-weighted power of the stereo pair, block by block
// (BS.1770 channel weights are 1 for left and right)
power(l, r) = (l : kWeighting : blockMeanSquare) + (r : kWeighting : blockMeanSquare);

momentary(l, r) = power(l, r) : lastBlocks(4) : toLufs
                : vbargraph("[0]Momentary [unit:LUFS]", -70, 0);
shortTerm(l, r) = power(l, r) : lastBlocks(30) : toLufs
                : vbargraph("[1]Short-term [unit:LUFS]", -70, 0);

process(l, r) = (l : attach(_, momentary(l, r)) : attach(_, shortTerm(l, r))), r;
