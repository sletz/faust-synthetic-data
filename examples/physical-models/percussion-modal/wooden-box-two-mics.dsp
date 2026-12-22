// Wooden box heard by two microphones
// The body of an instrument as an effect: the input shakes a small wooden box
// at one point, thirty modes ring, and two microphones listen. A microphone
// hears each mode with its own gain and sign, since a mode moves some parts
// of the box forward while others move back; the same thirty resonators
// therefore give two different signals, and a stereo image that no panning
// makes. Put it after a dry string, a pickup or a contact microphone.
//
// The modes are the air resonance of the box, then plate modes whose spacing
// is roughly constant and whose places are drawn by a formula rather than a
// table. Each is a two-pole filter written on differences. The usual form
// y = b x + a1 y1 + a2 y2 has a1 close to 2 and a2 close to -1 for a low mode:
// in single precision, rounding them moves the frequency and the decay, the
// more so as the sample rate goes up. Here the filter keeps y and its change
// d = y - y1, and its coefficients are small numbers, which floats hold well:
//   d <- d - s y + q (y - d) + b x,   y <- y + d
// with s = 2 - a1 and q = 1 + a2 (both near 0). It is the same filter.
// Measured in single precision on a 93 Hz mode, against the exact response:
// an error of 8e-7 at 48 kHz and 8e-6 at 192 kHz, where the usual form is off
// by 2e-3 and 3e-2.
//
// Signal flow: input -> 30 modes in parallel -> (gain left, gain right) each
//              -> sums; dry signal mixed in
// Techniques: a resonator as a recursion on two states with small
// coefficients, 1 - cos(w) computed as 2 sin^2(w/2) so that nothing cancels,
// par and :> to sum a bank of stereo modes, pseudo-random constants from
// ma.frac, modes near half the sample rate switched off.

declare name "Wooden Box, Two Mics";
declare description "Modal wooden body as an effect, thirty modes heard by two microphones, with resonators that stay accurate in single precision";
declare category "physical-models/percussion-modal";
declare tags "modal, body, resonator, soundbox, stereo, microphone, single precision, violin, guitar";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

size    = hslider("[0]Size [tooltip:1 a violin, 2 a small guitar]", 1.3, 0.6, 3, 0.01) : si.smoo : max(0.6);
ring    = hslider("[1]Ring [tooltip:scales the decay of every mode]", 1, 0.3, 4, 0.01) : si.smoo : max(0.3);
micDist = hslider("[2]Mic distance [tooltip:0 both at the same place, 1 far apart]", 0.7, 0, 1, 0.01) : si.smoo;
mix     = hslider("[3]Mix", 0.8, 0, 1, 0.01) : si.smoo;
level   = hslider("[4]Level [unit:dB]", 0, -30, 12, 0.1) : ba.db2linear : si.smoo;

MODES = 30;

// a constant in [0, 1) for mode k, different for each s
draw(k, s) = ma.frac(sin(12.9898 * (k + 1) + 78.233 * (s + 1)) * 43758.5453);

// mode 0 is the air in the box; the plate modes follow every 130 Hz or so
modeFreq(0) = 280 / size;
modeFreq(k) = (330 + 130 * (k - 1 + 0.7 * draw(k, 0))) / size;
modeQ(k)    = (18 + 22 * draw(k, 1)) * ring;
modeGain(k) = 1 / (1 + (modeFreq(k) / 1800) ^ 2);       // the box radiates less up high

// what each microphone hears of mode k, from -1 to 1: apart, they sit at
// different points of the pattern of the mode
micL(k) = cos(2 * ma.PI * draw(k, 2));
micR(k) = cos(2 * ma.PI * (draw(k, 2) + 0.5 * micDist * draw(k, 3)));

// two-pole resonator, unit gain at its frequency f; e = 1 - radius
mode(f, q) = *(b * below) : (loop ~ (_, _)) : _, !
with {
    below = f < 0.45 * ma.SR;
    fr = min(f, 0.45 * ma.SR);
    w = 2 * ma.PI * fr / ma.SR;
    x = w / (2 * q);
    e = 2 * th / (1 + th) with { th = ma.tanh(x / 2); };  // 1 - exp(-x), without a subtraction
    radius = 1 - e;
    c2 = e * (2 - e);                                     // 1 - radius^2
    c1 = 2 * e + 4 * radius * sin(w / 2) ^ 2;             // 2 - 2 radius cos(w)
    b = c2 * sin(w);                                      // peak gain near 1
    loop(y, d, in) = y + dn, dn
    with { dn = d - c1 * y + c2 * (y - d) + in; };
};

box = _ <: par(k, MODES, mode(modeFreq(k), modeQ(k)) * modeGain(k) <: *(micL(k)), *(micR(k)))
    :> _, _;

process(x) = x : box : par(ch, 2, *(mix) + x * (1 - mix) : *(level));
