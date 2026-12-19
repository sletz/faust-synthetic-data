// Anti-aliased hard clipper (first-order ADAA written by hand)
// A hard clipper flattens everything above the ceiling. Its sharp corners
// create harmonics far above the Nyquist frequency, which fold back into the
// audible band as inharmonic aliasing. Antiderivative anti-aliasing (ADAA,
// Parker, Zavalishin and Le Bivic, DAFx 2016) replaces the curve f(x) by the
// difference quotient of its antiderivative F between two consecutive
// samples:  y[n] = (F(x[n]) - F(x[n-1])) / (x[n] - x[n-1]).
// This is the average of f over the straight segment joining the two samples,
// which acts as a continuous-time lowpass applied before sampling. When two
// samples are almost equal, the quotient is ill-conditioned, and f at the
// midpoint is used instead. ADAA delays the signal by half a sample.
//
// For the clipper f(x) = clamp(x, -1, 1), the antiderivative is x^2/2 inside
// [-1, 1] and |x| - 1/2 outside. A switch compares ADAA with the naive clipper.
//
// Signal flow (each channel): input -> drive -> naive or ADAA clip
//                             -> * ceiling / drive compensation -> output
// Techniques: written from primitives: mem gives x[n-1], select2 handles the
// ill-conditioned case and the A/B switch, par(i, 2, ...) makes it stereo.

declare name "ADAA Hard Clipper";
declare description "Stereo hard clipper with hand-written first-order antiderivative anti-aliasing";
declare category "effects/distortion";
declare tags "distortion, hard clip, adaa, anti-aliasing, antiderivative, clipper, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

drive   = hslider("[0]Drive [unit:dB]", 12, 0, 36, 0.1) : ba.db2linear : si.smoo;
ceiling = hslider("[1]Ceiling [unit:dB]", -1, -24, 0, 0.1) : ba.db2linear : si.smoo;
naive   = checkbox("[2]Naive");

clip(x)  = max(-1, min(1, x));
clipF(x) = select2(abs(x) <= 1, abs(x) - 0.5, x * x / 2);   // antiderivative of clip

eps = 1e-5;

adaa(x) = select2(abs(dx) < eps, quotient, clip((x + x1) / 2))
with {
    x1 = x'; // previous sample
    dx = x - x1;
    // dx replaced by eps in the ill-conditioned case, to avoid a division by zero
    quotient = (clipF(x) - clipF(x1)) / select2(abs(dx) < eps, dx, eps);
};

clipper(x) = select2(naive, adaa(x), clip(x));

// Compensate the drive partly so that the loudness changes little.
channel(x) = clipper(x * drive) * ceiling / sqrt(drive);

process = par(i, 2, channel);
