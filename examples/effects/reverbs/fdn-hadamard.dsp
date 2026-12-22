// FDN reverb with an 8x8 Hadamard matrix
// A feedback delay network (Jot and Chaigne, 1991): eight delay lines of
// mutually prime lengths whose outputs are mixed by an orthogonal matrix and
// fed back into their inputs. The matrix is a Hadamard matrix built by hand
// with the recursive butterfly H(2n) = [H(n) H(n); H(n) -H(n)], scaled by
// 1/sqrt(8) so that it keeps the energy: the decay then depends only on the
// gain of each line, set from the reverb time (g = 10^(-3 d / T60)). A
// one-pole low-pass in each line makes the highs die faster.
//
// Signal flow: L, R -> spread to 8 lines (alternating signs) -> + feedback
//              -> 8 delays -> damping -> decay gains -> outputs L (even lines)
//              and R (odd lines); the lines -> Hadamard 8x8 -> feedback
// Techniques: a recursive Hadamard written with pattern matching on the size,
// si.bus and the :> merge to form sums and differences, an 8-channel ~ loop,
// de.fdelay with a smoothed size, per-line gains computed from T60 and ma.SR.

declare name "FDN Reverb (Hadamard)";
declare description "Eight-line feedback delay network reverb with a hand-written Hadamard matrix and per-line damping";
declare category "effects/reverbs";
declare tags "reverb, fdn, feedback delay network, hadamard, jot, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 8;

t60     = hslider("[0]Reverb Time [unit:s]", 2.5, 0.3, 10, 0.01) : si.smoo : max(0.3); // smoo starts at 0
size    = hslider("[1]Size", 1, 0.5, 2, 0.01) : si.smoo;
damping = hslider("[2]Damping", 0.35, 0, 0.9, 0.01) : si.smoo;
mix     = hslider("[3]Mix", 0.3, 0, 1, 0.01) : si.smoo;

// line lengths in samples at 48 kHz (all primes), scaled by size and rate
primes = (1153, 1327, 1559, 1789, 2017, 2251, 2477, 2729);
lineLength(i) = ba.take(i + 1, primes) * size * ma.SR / 48000;
MAXDELAY = 2 ^ 15; // samples: 2729 * 2 at 192 kHz is 21832

// Hadamard matrix, unnormalized: a butterfly then two half-size matrices
hadamard(1) = _;
hadamard(n) = butterfly(n) : hadamard(n / 2), hadamard(n / 2);

// (a1..ak, b1..bk) -> (a1+b1 .. ak+bk, a1-b1 .. ak-bk), k = n/2
butterfly(n) = si.bus(n) <: sums, diffs
with {
    k = n / 2;
    sums  = si.bus(n) :> si.bus(k);                            // the merge adds a_i + b_i
    diffs = (si.bus(k), par(i, k, *(-1))) :> si.bus(k);         // a_i - b_i
};

feedbackMatrix = hadamard(N) : par(i, N, *(1 / sqrt(N)));

// one line: delay, one-pole damping, gain for the reverb time
line(i) = de.fdelay(MAXDELAY, lineLength(i))
        : (*(1 - damping) : + ~ *(damping))
        : *(gain)
with {
    gain = 10 ^ (-3 * lineLength(i) / (t60 * ma.SR));
};

// the input pair spread over the 8 lines with alternating signs
inputSpread = _, _ <: par(i, N, *(sign(i)))
with {
    sign(i) = 1 - 2 * (int(i / 2) % 2); // +, +, -, -, +, +, -, -
};

// the network: the 8 feedback signals are added to the 8 inputs
network = (si.bus(2 * N) :> par(i, N, line(i))) ~ feedbackMatrix;

// even lines to the left, odd lines to the right; the reverberant energy
// grows with T60, so the level is scaled by 1/sqrt(T60) to stay even
outputMix = si.bus(N) <: evens, odds
with {
    level = 0.25 / sqrt(t60);
    evens = par(i, N / 2, (_, !)) :> *(level);
    odds  = par(i, N / 2, (!, _)) :> *(level);
};

reverb = inputSpread : network : outputMix;

process(l, r) = l, r : reverb : *(mix) + l * (1 - mix), *(mix) + r * (1 - mix);
