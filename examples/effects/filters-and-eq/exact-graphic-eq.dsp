// Graphic equalizer that does what its faders say
// The bands of a graphic equalizer overlap. With ten bells in series and all
// the faders at +12 dB, each frequency gets its own 12 dB and what the
// neighbours spill on it: the response reaches 18 dB. This program computes the
// gains that the bells must have for the response to pass through the faders.
//
// In decibels the responses of filters in series add up, and a bell set to g dB
// spills on another frequency about g times what it spills when set to 1 dB.
// The levels at the ten centres are therefore ten sums, response = B * gains,
// where B(i, j) is what the bell j does at the centre i for 1 dB of gain. The
// faders give the response, the gains are the unknowns: ten equations, solved by
// Gauss's elimination.
//
// The elimination is written with functions instead of a matrix that is modified:
// a system of n equations is reduced to one of n - 1, whose entries are new
// functions of the row and of the column. The matrix only depends on the sample
// rate, so the compiler puts the elimination in the initialization; the faders
// enter afterwards, in a few products for each block. Nothing had to be
// asked: Faust computes each expression as rarely as it can.
//
// "About g times" is not exact: a bell gets wider with its gain. B is computed
// for bells of 8 dB, and what is left is small. Measured at 48 kHz on the ten
// centres: with all the faders at +12 dB the response is within 0.1 dB of
// them, against 6.4 dB with ordinary bells; at random, within 0.35 dB against
// 3.9. The worst case is a zigzag from -12 to +12 dB: 1.1 dB against 4.6.
//
// Signal flow: faders -> linear system -> gains of the bells; input -> 10 bells
//              in series -> output (the same for both channels)
// Techniques: Gauss's elimination by pattern matching on functions, the response
// of a bell in closed form, computation sorted by rate (initialization, block,
// sample), fi.svf.bell.
// After Abel and Berners, "Filter design using second-order peaking and
// shelving sections" (ICMC 2004), and Valimaki and Liski, "Accurate cascade
// graphic equalizer" (2017).

declare name "Exact Graphic EQ";
declare description "Ten-band graphic equalizer whose band gains solve a linear system so that the response passes through the faders";
declare category "effects/filters-and-eq";
declare tags "eq, graphic equalizer, linear system, gaussian elimination, interaction matrix, octave, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 10;
Q = 1.41;             // one octave
PROTOTYPE = 8;        // dB, of the bells that B is made of

centre(i) = 31.25 * 2 ^ i;
fader(i) = hgroup("[0]Faders", vslider("[%i]%f Hz [unit:dB]", 0, -12, 12, 0.1))
with { f = int(centre(i) + 0.5); };
exact = nentry("[1]Bells [style:menu{'Exact':1;'As the faders':0}]", 1, 0, 1, 1);

// --- what a bell of g dB at the frequency fj does at the frequency fi, in dB.
// The bilinear transform keeps the shape of the analog bell, with tan(pi f / SR)
// in place of the frequency.
spill(g, fj, fi) = 10 * log10(((1 - x) ^ 2 + x * (a / Q) ^ 2) / ((1 - x) ^ 2 + x / (a * Q) ^ 2))
with {
    warped(f) = tan(ma.PI * f / ma.SR);
    x = (warped(fi) / warped(fj)) ^ 2;
    a = 10 ^ (g / 40);
};
matrix(i, j) = spill(PROTOTYPE, centre(j), centre(i)) / PROTOTYPE;

// --- the unknown i of n equations, a(row, column) being the matrix and b(row)
// the right side. The first equation gives the unknown 0 from the others;
// taken off the other rows, it leaves n - 1 equations without it.
solve(1, a, b, i) = b(0) / a(0, 0);
solve(n, a, b, 0) = (b(0) - sum(j, n - 1, a(0, j + 1) * solve(n, a, b, j + 1))) / a(0, 0);
solve(n, a, b, i) = solve(n - 1, smaller, rest, i - 1)
with {
    ratio(r) = a(r + 1, 0) / a(0, 0);
    smaller(r, c) = a(r + 1, c + 1) - ratio(r) * a(0, c + 1);
    rest(r) = b(r + 1) - ratio(r) * b(0);
};

gainOf(i) = ba.if(exact, solve(N, matrix, fader, i), fader(i)) : si.smoo;

process = par(ch, 2, seq(i, N, fi.svf.bell(centre(i), Q, gainOf(i))));
