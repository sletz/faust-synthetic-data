// Emphasis saturator
// A soft saturator wrapped between a pre-emphasis and the exact inverse
// de-emphasis filter, the trick of tape recorders and of many drive
// pedals: a first-order shelf boosts the highs before the nonlinearity and
// its inverse cuts them back after it. Clean, quiet signals come out with
// a flat response, but the high frequencies now reach the clipping first,
// so the distortion gets brighter and edgier; with a negative emphasis the
// lows clip first and the sound gets fatter. A bias makes the saturation
// asymmetric (even harmonics, as in a single-ended tube stage); the DC
// offset it creates is removed by a DC blocker.
//
// Signal flow: input -> fi.tf1 pre-emphasis shelf (+E dB above fc)
//              -> drive -> tanh(x + bias) - tanh(bias)
//              -> fi.tf1 de-emphasis (exact inverse) -> fi.dcblockerat
//              -> output level -> output, the whole chain under ba.bypass1
// Techniques: a first-order high shelf designed by the bilinear transform
// and run with fi.tf1, its inverse obtained by swapping the numerator and
// the denominator (possible because the shelf is minimum phase), a biased
// tanh shifted back to 0 at rest, fi.dcblockerat after the asymmetric
// stage, ba.bypass1 for an in/out switch.

declare name "Emphasis Saturator";
declare description "Asymmetric tanh saturator between a first-order pre-emphasis shelf and its exact inverse, with DC blocker";
declare category "effects/distortion";
declare tags "saturation, pre-emphasis, de-emphasis, tanh, asymmetric, dc blocker, tf1";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

bypass   = checkbox("[0]Bypass");
drive    = hslider("[1]Drive [unit:dB]", 12, 0, 40, 0.1) : ba.db2linear : si.smoo;
emphasis = hslider("[2]Emphasis [unit:dB] [tooltip:positive: highs clip first; negative: lows clip first]", 9, -12, 12, 0.1) : si.smoo;
corner   = hslider("[3]Emphasis corner [unit:Hz] [scale:log]", 700, 100, 5000, 1) : si.smoo : max(100);
bias     = hslider("[4]Bias [tooltip:asymmetry, even harmonics]", 0.3, 0, 0.6, 0.01) : si.smoo;
level    = hslider("[5]Output [unit:dB]", -9, -30, 6, 0.1) : ba.db2linear : si.smoo;

// first-order high shelf H(s) = (G s + 1) / (s + 1), corner at fc, after the
// bilinear transform s = c (1 - 1/z) / (1 + 1/z), c = 1 / tan(pi fc / SR)
G = ba.db2linear(emphasis);
c = 1 / tan(ma.PI * corner / ma.SR);
b0 = (G * c + 1) / (c + 1);
b1 = (1 - G * c) / (c + 1);
a1 = (1 - c) / (1 + c);

preEmphasis = fi.tf1(b0, b1, a1);
// 1 / H(z): numerator and denominator swapped, normalized by the new a0 = b0
deEmphasis  = fi.tf1(1 / b0, a1 / b0, b1 / b0);

// biased tanh, shifted so that 0 stays 0: the positive half-wave saturates
// at 1 - tanh(bias), the negative one at -1 - tanh(bias)
saturate(x) = ma.tanh(x + bias) - ma.tanh(bias);

saturator = preEmphasis : *(drive) : saturate
          : deEmphasis : fi.dcblockerat(15);

process = ba.bypass1(bypass, saturator) : *(level);
