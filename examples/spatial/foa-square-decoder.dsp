// First-order Ambisonics: encode, rotate, decode to a square
// A mono source is encoded at an azimuth into horizontal first-order
// B-format, the whole sound field is rotated, and the result is decoded to
// four loudspeakers on a square. Everything is written by hand from the
// B-format equations (Gerzon, 1973; FuMa weighting of W):
//
//   W = s / sqrt(2)      X = s * cos(theta)      Y = s * sin(theta)
//
// A rotation of the field by phi leaves W unchanged and turns (X, Y) like a
// 2-D vector: X' = X cos(phi) - Y sin(phi), Y' = X sin(phi) + Y cos(phi).
// Each loudspeaker at azimuth a_k receives a virtual microphone pointed at
// it:  feed_k = (1 - d) * sqrt(2) * W + d * (X' cos(a_k) + Y' sin(a_k)),
// with d = 0 an omni (every speaker equal), d = 0.5 a cardioid (nothing in
// the opposite speaker) and d = 1 a figure of eight. Speakers are at 45
// (front left), -45 (front right), -135 (back right) and 135 degrees (back
// left), azimuths counted counter-clockwise from the front.
//
// Signal flow: mono -> encoder (W, X, Y) -> rotation -> 4 virtual mics
//              -> FL, FR, BR, BL
// Techniques: B-format written as three parallel gains, rotation as a 2x2
// matrix on (X, Y), decoder as par over the speaker angles with a dot
// product, a slow automatic rotation from os.lf_sawpos.

declare name "FOA Square Decoder";
declare description "Hand-written first-order Ambisonics encoder, field rotation and square decoder";
declare category "spatial";
declare tags "ambisonics, b-format, encoder, decoder, rotation, quad, surround";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

deg2rad = *(ma.PI / 180);

azimuth = hslider("[0]Azimuth [unit:deg]", 30, -180, 180, 1) : deg2rad : si.smoo;
rotRate = hslider("[1]Rotation speed [unit:Hz]", 0.05, -1, 1, 0.01);
pattern = hslider("[2]Directivity [tooltip:0 omni, 0.5 cardioid, 1 figure of eight]", 0.5, 0, 1, 0.01) : si.smoo;
level   = hslider("[3]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

// mono -> W, X, Y
encode(theta) = _ <: *(1 / sqrt(2)), *(cos(theta)), *(sin(theta));

// turn the field by phi around the listener; W is not affected
rotate(phi, w, x, y) = w, x * cos(phi) - y * sin(phi), x * sin(phi) + y * cos(phi);

// one virtual microphone of directivity d pointed at azimuth a
virtualMic(a, d, w, x, y) = (1 - d) * sqrt(2) * w + d * (x * cos(a) + y * sin(a));

speakerAngles = (45, -45, -135, 135);   // FL, FR, BR, BL in degrees

decode(d) = _, _, _ <: par(k, 4, virtualMic(deg2rad(ba.take(k + 1, speakerAngles)), d));

// the field turns slowly by itself; the phase wraps at a full turn, where
// the rotation matrix is continuous
spin = os.lf_sawpos(rotRate) * 2 * ma.PI;

process = *(level) : encode(azimuth) : rotate(spin) : decode(pattern);
