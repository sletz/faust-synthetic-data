// FDN reverb with a Householder matrix
// A feedback delay network of six lines mixed by a Householder reflection,
// I - (2/N) * ones: every line receives its own output minus 2/N times the
// sum of all of them. The matrix is orthogonal, so it keeps the energy and
// the decay depends on the gains of the lines only. It costs one sum, one
// product and N subtractions, whatever N is, and N can be any number, where a
// Hadamard matrix (see fdn-hadamard.dsp) needs a power of two. The price: as
// N grows, each line keeps most of its own signal (1 - 2/N) and the echoes
// spread more slowly, so two all-pass filters thicken the input first.
//
// The reverb time is set separately for low and high frequencies. For a line
// of d samples, the gains needed at 0 Hz and at half the sample rate are
// 10^(-3 d / (T60 * SR)), with one T60 each; a one-pole filter
// b / (1 - p z^-1) has exactly these two gains when p = (1 - r) / (1 + r) and
// b = low * (1 - p), with r = high / low (Jot and Chaigne, 1991).
//
// Signal flow: L, R -> two all-passes each -> six lines + feedback -> decay
//              filters -> outputs (alternating signs) and Householder matrix
//              -> feedback
// Techniques: the matrix written as a merge (:>) and a split (<:), without
// coefficients, ro.interleave to pair two buses, par over a list of line
// lengths, a one-pole filter designed from two decay times, a Schroeder
// all-pass written with ~.

declare name "FDN Reverb (Householder)";
declare description "Six-line feedback delay network with a Householder matrix written as one sum, and separate low and high decay times";
declare category "effects/reverbs";
declare tags "reverb, fdn, feedback delay network, householder, jot, decay time, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 6;

t60low  = hslider("[0]Low decay [unit:s]", 2.4, 0.3, 12, 0.01) : si.smoo : max(0.3);  // smoo starts at 0
t60high = hslider("[1]High decay [unit:s][tooltip:at half the sample rate]", 0.6, 0.1, 6, 0.01) : si.smoo : max(0.1);
mix     = hslider("[2]Mix", 0.3, 0, 1, 0.01) : si.smoo;

// line lengths in milliseconds, without a common ratio, and in whole samples
lengthsMs = (29.3, 34.1, 38.9, 43.7, 50.3, 57.1);
lineLength(i) = int(ba.take(i + 1, lengthsMs) * ma.SR / 1000 + 0.5);
MAXLINE = 16384;                 // 57.1 ms at 192 kHz is 10963 samples

// x(i) - (2/N) * (x(0) + ... + x(N-1))
householder(n) = si.bus(n) <: si.bus(n), (si.bus(n) :> *(-2 / n) <: si.bus(n))
               : ro.interleave(n, 2) : par(i, n, +);

// the delay line and its decay filter; the ~ of the network adds one sample
line(i) = de.delay(MAXLINE, lineLength(i) - 1) : *(low * (1 - p)) : + ~ *(p)
with {
    gainFor(t60) = pow(10, -3 * lineLength(i) / (t60 * ma.SR));
    low = gainFor(t60low);
    r = min(1, gainFor(t60high) / low);      // the highs never outlast the lows
    p = (1 - r) / (1 + r);
};

network = (ro.interleave(N, 2) : par(i, N, + : line(i))) ~ householder(N);

// Schroeder all-pass: v = x + g v[n-d], y = v[n-d] - g v
allpass(ms, g) = (+ <: (de.delay(4096, d - 1), *(-g))) ~ *(g) : mem, _ : +
with { d = int(ms * ma.SR / 1000); };

diffuse(k) = allpass(4.7 + 0.6 * k, 0.6) : allpass(11.3 + 0.9 * k, 0.6);

// even lines take the left input, odd lines the right one
spread = _, _ <: si.bus(N);

// the outputs read the lines with alternating signs, so that what the lines
// have in common cancels; the level is evened out for the reverb time
stereoTaps = si.bus(N) <: tap(0), tap(1) : par(ch, 2, *(0.6 / sqrt(t60low)))
with {
    tap(ch) = par(i, N, *((i % 2 == ch) * (1 - 2 * (int(i / 2) % 2)))) :> _;
};

reverb = diffuse(0), diffuse(1) : spread : network : stereoTaps;

process(l, r) = l, r : reverb : *(mix) + l * (1 - mix), *(mix) + r * (1 - mix);
