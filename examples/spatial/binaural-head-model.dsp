// Binaural panner with a spherical head model
// Places a mono source around the listener's head for headphone listening,
// using the two main cues of lateral localization, after the spherical head
// model of Brown and Duda (1998):
//   - interaural time difference (ITD): the far ear hears the sound later.
//     For an ear at angle t from the source, the extra path around a head of
//     radius a is  -a/c * cos(t)  when t < 90 degrees (the ear sees the
//     source) and  a/c * (t - pi/2)  behind it (the wave wraps around the
//     head). A constant a/c makes both delays positive.
//   - interaural level difference (ILD): the head shadows the high
//     frequencies of the far ear. Each ear gets a one-pole one-zero shelf
//       H(s) = (alpha * s + beta) / (s + beta),   beta = 2c / a
//     with alpha = 1 + alphaMin/2 + (1 - alphaMin/2) * cos(t * 180/150 deg):
//     alpha near 2 boosts the highs (+6 dB) for the ear facing the source,
//     alpha near 0.1 cuts them for the ear in the shadow; the low end, whose
//     wavelength is larger than the head, is the same in both ears.
// No pinna or elevation cues: the source moves on the horizontal plane and
// front and back are confusable, as with any model of this simplicity.
//
// Signal flow: mono -> (left ear: fractional delay -> head shadow,
//                       right ear: fractional delay -> head shadow) -> L, R
// Techniques: the shelf discretized by the bilinear transform and written
// from primitives (one zero, one pole, ~), de.fdelay for sub-sample ITD,
// the angle between source and ear from acos(cos(...)), si.smoo on azimuth.

declare name "Binaural Head Model";
declare description "Headphone panner with spherical-head ITD and head-shadow ILD (Brown-Duda model)";
declare category "spatial";
declare tags "binaural, headphones, itd, ild, head shadow, hrtf, panner";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

azimuth = hslider("[0]Azimuth [unit:deg] [tooltip:0 front, 90 right, -90 left, 180 behind]", 45, -180, 180, 1)
        * ma.PI / 180 : si.smoo;
radius  = hslider("[1]Head radius [unit:cm]", 8.75, 6, 12, 0.05) / 100;
level   = hslider("[2]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

c = 343;                // speed of sound, m/s
alphaMin = 0.1;         // strongest shadow (about -20 dB at high frequencies)
thetaMin = 150 * ma.PI / 180;  // angle of the deepest shadow

// angle in [0, pi] between the source and an ear at azimuth earAz
earAngle(earAz) = acos(cos(azimuth - earAz));

// travel time to the ear, in seconds (Brown-Duda, plus a/c to stay positive)
earDelay(t) = radius / c + select2(t < ma.PI / 2, radius / c * (t - ma.PI / 2), -radius / c * cos(t));

// head shadow: H(s) = (alpha s + beta) / (s + beta), bilinear with K = 2 SR
headShadow(t) = _ <: *(b0), (mem : *(b1)) :> + : (+ ~ *(-a1))
with {
    alpha = 1 + alphaMin / 2 + (1 - alphaMin / 2) * cos(t / thetaMin * ma.PI);
    beta  = 2 * c / radius;
    K  = 2 * ma.SR;
    b0 = (alpha * K + beta) / (K + beta);
    b1 = (beta - alpha * K) / (K + beta);
    a1 = (beta - K) / (K + beta);
};

maxDelay = 256;  // samples: the largest ITD is under 1 ms at 192 kHz

ear(earAz) = de.fdelay(maxDelay, earDelay(t) * ma.SR) : headShadow(t)
with { t = earAngle(earAz); };

// the ear facing the source gains up to +6 dB in the highs: halve both
// outputs to keep the headroom
process = *(level) <: ear(0 - ma.PI / 2), ear(ma.PI / 2) : *(0.5), *(0.5);
