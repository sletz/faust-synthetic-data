// Higher-order Ambisonics panner for a ring of 8 loudspeakers
// A mono source is encoded into 2-D third-order Ambisonics (7 circular
// harmonics), its image is made wider or sharper, the whole field turns
// slowly, and the field is decoded for 8 loudspeakers equally spaced on a
// circle. The decoder weighting can be chosen: basic (sharpest, with
// out-of-phase side lobes), max-rE (energy concentrated towards the source,
// for a listener at the centre) or in-phase (no negative gains, for a large
// audience).
//
// Signal flow: mono -> ho.encoder(3) -> ho.wider -> ho.rotate
//              -> ho.optim -> ho.decoder(3, 8) -> 8 speakers
// Techniques: the hoa.lib functions (CICM HOA library, ACN order, SN2D
// normalization), the order N and the number of speakers P as compile-time
// constants, si.bus to name the 2N+1 harmonic signals. Speaker 0 is at
// azimuth 0 (front) and the others follow counter-clockwise every 45
// degrees. hoa.lib is LGPL with the FAUST exception, which leaves the
// license of the generated code free: this example stays MIT.

declare name "HOA Ring Panner";
declare description "Third-order 2-D Ambisonics encoder, widener, rotation and 8-speaker ring decoder";
declare category "spatial";
declare tags "ambisonics, hoa, higher order, encoder, decoder, rotation, multichannel";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 3;   // Ambisonics order: 2N+1 = 7 circular harmonics
P = 8;   // loudspeakers on the ring (at least 2N+1, 2N+2 is the usual choice)

azimuth = hslider("[0]Azimuth [unit:deg]", 0, -180, 180, 1) * ma.PI / 180 : si.smoo;
width   = hslider("[1]Sharpness [tooltip:1 keeps every order, 0 leaves only the omnidirectional part]", 1, 0, 1, 0.01) : si.smoo;
rotRate = hslider("[2]Rotation speed [unit:Hz]", 0.1, -2, 2, 0.01);
optim   = nentry("[3]Decoder [style:menu{'Basic':0;'Max-rE':1;'In-phase':2}]", 1, 0, 2, 1);
level   = hslider("[4]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

spin = os.lf_sawpos(rotRate) * 2 * ma.PI;

// ho.encoder takes the signal as an argument: wrap it as a 1-input block
encode(x) = ho.encoder(N, x, azimuth);

process = *(level)
        : encode
        : ho.wider(N, width)
        : ho.rotate(N, spin)
        : ho.optim(N, optim)
        : ho.decoder(N, P);
