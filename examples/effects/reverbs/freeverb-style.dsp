// Freeverb-style stereo reverb
// A re-implementation of the structure of Freeverb (Jezar at Dreampoint,
// 2000, public domain), the Schroeder-Moorer reverb used in countless
// plugins. Each channel has eight "low-pass feedback combs" in parallel: a
// comb whose feedback passes a one-pole low-pass, so that high frequencies
// die faster, as in a real room. Four allpasses in series then diffuse the
// echoes. The right channel uses the same delays lengthened by a small
// stereo spread, which decorrelates the two sides.
//
// Signal flow: (L + R) * input gain -> [8 damped combs in parallel -> sum
//              -> 4 allpasses] x 2 channels (right delays + spread)
//              -> width matrix -> output = dry + wet
// Techniques: written from the primitives: the damped comb as a recursion
// with a one-pole low-pass inside the loop, the allpass of Freeverb
// (y = v[n-d] - x, v = x + g v[n-d]), delay tunings for 44.1 kHz rescaled to
// ma.SR, par, seq and sum over lists read with ba.take.

declare name "Freeverb-Style Reverb";
declare description "Stereo reverb with eight damped feedback combs and four allpasses per channel, in the manner of Freeverb";
declare category "effects/reverbs";
declare tags "reverb, freeverb, schroeder-moorer, comb filter, allpass, stereo, damping";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

roomSize = hslider("[0]Room Size", 0.7, 0, 1, 0.01) : si.smoo;
damping  = hslider("[1]Damping", 0.4, 0, 1, 0.01) : si.smoo;
width    = hslider("[2]Width", 1, 0, 1, 0.01) : si.smoo;
wet      = hslider("[3]Wet", 0.3, 0, 1, 0.01) : si.smoo;
dry      = hslider("[4]Dry", 0.6, 0, 1, 0.01) : si.smoo;

// delay tunings in samples at 44.1 kHz
combTunings   = (1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617);
allpassTuning = (556, 441, 341, 225);
SPREAD    = 23;     // extra samples for the right channel
INPUTGAIN = 0.01;   // the eight combs add up: keep their sum below 0 dBFS
APGAIN    = 0.5;

// rescale a 44.1 kHz tuning to the current sample rate
tune(n) = int(n * ma.SR / 44100) : max(2);

// room size and damping mapped as in the original: feedback 0.7..0.98
feedback = roomSize * 0.28 + 0.7;
damp     = damping * 0.4;

// comb whose feedback goes through y = (1 - damp) x + damp y[n-1]
dampedComb(d) = (+ : @(d - 1)) ~ (lowpass : *(feedback)) : mem
with {
    lowpass = *(1 - damp) : + ~ *(damp);
};

// Freeverb allpass: v(n) = x(n) + g v(n - d), y(n) = v(n - d) - x(n)
// (only an approximate allpass, a well-known quirk of the original)
allpass(d) = _ <: (+ ~ (@(d - 1) : *(APGAIN)) : @(d)), _ : -;

// one channel of the reverb, its delays lengthened by `extra` samples
channel(extra) = _ <: par(i, 8, dampedComb(tune(ba.take(i + 1, combTunings) + extra))) :> _
               : seq(i, 4, allpass(tune(ba.take(i + 1, allpassTuning) + extra)));

// width: 1 keeps the channels apart, 0 makes the reverb mono
widthMatrix(l, r) = l * a + r * b, r * a + l * b
with {
    a = (1 + width) / 2;
    b = (1 - width) / 2;
};

reverb(l, r) = (l + r) * INPUTGAIN <: channel(0), channel(SPREAD) : widthMatrix;

process(l, r) = reverb(l, r) : *(wet), *(wet) : +(l * dry), +(r * dry);
