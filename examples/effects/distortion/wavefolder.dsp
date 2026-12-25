// West-coast wavefolder
// A wavefolder in the style of the timbre circuits of west-coast synthesizers:
// instead of flattening the peaks like a clipper, it reflects them back toward
// zero each time the signal crosses a threshold, so a louder input produces
// more and more folds and a bright, vocal, ringing spectrum. As in the
// analog circuits, the curve is the sum of several parallel folding cells:
// the direct signal plus five cells that start at the thresholds 1, 3, 5, 7
// and 9 with alternating slopes -2 and +2. The sum is a triangle-shaped
// transfer curve that stays between -1 and 1 for inputs up to +-11.
//
// Each cell uses a softplus instead of a sharp corner (max(z, 0)): the
// Softness control rounds the folds, which reduces the aliasing and sounds
// more like the diodes of a real circuit. A Symmetry offset before the folder
// creates even harmonics; a DC blocker removes the offset afterwards.
//
// Signal flow: input -> fold gain + symmetry -> sum of 6 cells -> DC blocker
//              -> one-pole tone filter -> dry/wet mix -> level
// Techniques: written from primitives: sum(i, N, ...) builds the parallel
// cells, a numerically stable softplus (no overflow of exp), odd symmetry by
// ma.signum, the DC blocker and the tone filter are written with ~.

declare name "West-Coast Wavefolder";
declare description "Six-cell wavefolder with rounded folds, symmetry offset and tone control";
declare category "effects/distortion";
declare tags "distortion, wavefolder, west coast, folding, waveshaper, harmonics";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

fold     = hslider("[0]Fold", 4, 1, 10, 0.01) : si.smoo;
symmetry = hslider("[1]Symmetry", 0, -1, 1, 0.01) : si.smoo;
softness = hslider("[2]Softness", 0.15, 0.01, 0.5, 0.01) : si.smoo;
tone     = hslider("[3]Tone [unit:Hz] [scale:log]", 6000, 500, 18000, 1) : si.smoo;
mix      = hslider("[4]Mix", 1, 0, 1, 0.01) : si.smoo;
level    = hslider("[5]Level [unit:dB]", -6, -30, 0, 0.1) : ba.db2linear : si.smoo;

nCells = 5;

// Smooth version of max(z, 0); w is the width of the rounded corner.
softplus(w, z) = max(z, 0) + w * log(1 + exp(0 - abs(z) / w));

// Folding curve for x >= 0: x - 2(x-1)+ + 2(x-3)+ - 2(x-5)+ ...
// extended to negative inputs by odd symmetry.
folder(x) = ma.signum(x) * (m + sum(i, nCells, cell(i)))
with {
    m = abs(x);
    t(i) = 2 * i + 1;
    // minus its value at m = 0, so that the curve stays continuous at zero
    cell(i) = 2 * pow(-1, i + 1) * (softplus(softness, m - t(i)) - softplus(softness, 0 - t(i)));
};

dcBlock(x) = x - x' : + ~ *(pole)
with { pole = exp(-2 * ma.PI * 12 / ma.SR); };   // corner at 12 Hz

onePoleLowpass(fc) = *(1 - p) : + ~ *(p)
with {
    p = exp(-2 * ma.PI * fc / ma.SR);
};

wet(x) = folder(fold * x + symmetry) - folder(symmetry) : dcBlock : onePoleLowpass(tone);

process(x) = (x * (1 - mix) + wet(x) * mix) * level;
