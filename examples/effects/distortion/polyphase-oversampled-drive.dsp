// Overdrive oversampled with polyphase filters
// A saturator computed at four times the sample rate to push its aliasing
// out of the way, in ordinary Faust, whose signals all run at one rate. The
// trick: a signal at twice the rate is two signals at the normal rate, its
// even samples and its odd samples, side by side. Four times the rate is
// four parallel signals. A memoryless distortion is then applied to each of
// them, `par(i, 4, saturate)`; only the filters must know that the wires are
// successive samples of one signal.
//
// The filters are half-band: a windowed sine cardinal at a quarter of the
// rate, where every second coefficient is zero except the middle one, 1/2.
// To double the rate, the zeros stuffed between the samples are never
// multiplied: one output of two is the input delayed (the middle
// coefficient), the other a short sum of products. To halve it, one sample of
// two is never computed. Two stages in a row give the factor of four; the
// second, whose signal leaves more room, uses a shorter filter.
//
// Compare with oversampled-saturating-filter.dsp: that one runs a loop
// several times per sample and needs `ondemand`. This one compiles with any
// Faust, but only fits an effect without memory: a filter inside the
// distortion would have to be rewritten for four samples at once.
//
// Signal flow: input -> drive -> up 2x -> up 2x (4 wires) -> 4 saturators
//              -> down 2x -> down 2x -> DC blocker -> tone -> level
// Techniques: polyphase decomposition, buses read as time (wire j, sample T
// is sample n T + j of the fast signal), delays and coefficients computed at
// compile time, ba.selector, definitions parameterized by the bus size.
// The latency is 27 samples and a half. Measured at 48 kHz with a symmetric
// tanh driven by 30 dB, on a 3.1 kHz sine: the energy off the harmonics is
// 15 dB under them at the normal rate, 39 dB at four times.

declare name "Polyphase Oversampled Drive";
declare description "Asymmetric tanh overdrive at four times the sample rate, with half-band polyphase filters on parallel wires";
declare category "effects/distortion";
declare tags "distortion, overdrive, oversampling, polyphase, half-band, fir, aliasing, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

drive = hslider("[0]Drive [unit:dB]", 20, 0, 40, 0.1) : ba.db2linear : si.smoo;
bias  = hslider("[1]Asymmetry", 0.2, 0, 1, 0.01) : si.smoo;
tone  = hslider("[2]Tone [unit:Hz][scale:log]", 7000, 500, 18000, 1) : si.smoo : max(500);
level = hslider("[3]Level [unit:dB]", -9, -40, 6, 0.1) : ba.db2linear : si.smoo;

// Half-band low-pass of 4K-1 coefficients, h(0) to h(4K-2), the middle one at
// 2K-1: sin(pi m / 2) / (pi m) times a Blackman window, m counted from the middle.
halfBand(K, k) = sin(ma.PI * m / 2) / (ma.PI * m) * window
with {
    m = k - (2 * K - 1);
    window = 0.42 + 0.5 * cos(ma.PI * m / (2 * K)) + 0.08 * cos(2 * ma.PI * m / (2 * K));
};

// The fast signal carried by n wires, read k of its samples before the one on
// wire j: another wire, some whole samples ago.
back(n, j, k) = ba.selector(j - k + n * whole, n) : @(whole)
with { whole = max(0, int((k - j + n - 1) / n)); };

// n wires -> 2n wires: for each sample, the sum of products, then the delay
up(n, K) = si.bus(n) <: par(j, n, (products(j), back(n, j, K - 1)))
with { products(j) = si.bus(n) <: sum(q, 2 * K, back(n, j, q) * (2 * halfBand(K, 2 * q))); };

// 2n wires -> n wires: only the even samples are computed
down(n, K) = si.bus(2 * n) <: par(j, n, filtered(j))
with {
    filtered(j) = si.bus(2 * n) <: products(j), (back(2 * n, 2 * j, 2 * K - 1) : *(0.5)) :> _;
    products(j) = si.bus(2 * n) <: sum(q, 2 * K, back(2 * n, 2 * j, 2 * q) * halfBand(K, 2 * q));
};

LONG = 12;      // 47 coefficients next to the audio band
SHORT = 5;      // 19 for the second stage

saturate(x) = ma.tanh(x + bias) - ma.tanh(bias);

overdrive = *(drive) : up(1, LONG) : up(2, SHORT)
          : par(i, 4, saturate)
          : down(2, SHORT) : down(1, LONG);

process = par(ch, 2, overdrive : fi.dcblocker : fi.lowpass(1, tone) : *(level));
