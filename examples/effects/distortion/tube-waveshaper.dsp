// Asymmetric tube-like waveshaper
// A single triode-flavoured saturation stage. A bias voltage is added before
// an asymmetric curve: the positive half-wave compresses gently and early
// (grid conduction), the negative half-wave runs longer before it flattens
// (cutoff). The asymmetry creates even harmonics, the warm "tube" colour, but
// also a DC offset that moves with the level; a DC blocker removes it. A
// pre-emphasis shelf before the curve and the opposite de-emphasis after it
// make the treble distort a little more than the bass, as in a real stage
// with a cathode bypass capacitor.
//
// Signal flow: input -> pre-emphasis -> gain + bias -> asymmetric curve
//              -> remove the static offset of the bias -> DC blocker
//              -> de-emphasis -> level
// Techniques: written from primitives: the curve uses exp and select2, the
// DC blocker and the one-pole shelves are difference equations with the ~
// operator, coefficients computed from ma.SR.

declare name "Tube Waveshaper";
declare description "Asymmetric triode-like saturation with bias, emphasis filters and DC blocking";
declare category "effects/distortion";
declare tags "distortion, tube, triode, asymmetric, even harmonics, bias, dc blocker";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gain     = hslider("[0]Gain [unit:dB]", 18, 0, 40, 0.1) : ba.db2linear : si.smoo;
bias     = hslider("[1]Bias", 0.3, -0.8, 0.8, 0.01) : si.smoo;
emphasis = hslider("[2]Emphasis [unit:dB]", 6, 0, 12, 0.1) : si.smoo;
level    = hslider("[3]Level [unit:dB]", -6, -30, 6, 0.1) : ba.db2linear : si.smoo;

// Asymmetric curve: slope 1 at 0, limit +1 on the positive side,
// limit -2 on the negative side (it clips later and harder).
triode(x) = select2(x > 0, negative, positive)
with {
    // each branch only sees its own half, so that exp never overflows
    positive = 1 - exp(0 - max(x, 0));
    negative = 2 * (exp(min(x, 0) / 2) - 1);
};

// One-pole DC blocker: y[n] = x[n] - x[n-1] + R * y[n-1], corner near 10 Hz.
dcBlock = _ <: _, mem : - : + ~ *(R)
with {
    R = exp(-2 * ma.PI * 10 / ma.SR);
};

// First-order high shelf, built as dry + k * (input - one-pole lowpass):
// gain 1 in the bass, 1 + k in the treble.
shelf(fc, k) = _ <: _, (_ <: _, lowpass : -) : _, *(k) : +
with {
    p = exp(-2 * ma.PI * fc / ma.SR);
    lowpass = *(1 - p) : + ~ *(p);
};

// The de-emphasis is the exact inverse of the pre-emphasis shelf.
// shelf(z) = ((1 + k p) - p (1 + k) z^-1) / (1 - p z^-1), so its inverse is a
// one-zero filter (the pole of the shelf) followed by a one-pole filter (the
// zero of the shelf), stable because p < 1.
deShelf(fc, k) = fir : *(1 / (1 + k * p)) : + ~ *(a)
with {
    p = exp(-2 * ma.PI * fc / ma.SR);
    a = p * (1 + k) / (1 + k * p);
    fir = _ <: _, mem * p : -;
};

k = ba.db2linear(emphasis) - 1;
fc = 700;

stage(x) = triode(gain * x + bias) - triode(bias);

process = shelf(fc, k) : stage : dcBlock : deShelf(fc, k) : *(level);
