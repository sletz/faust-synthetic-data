// Struck rectangular plate (modal, stereo pickups)
// A thin rectangular metal plate, simply supported on its four edges, struck
// at one point and listened to at two others. For such a plate the
// Kirchhoff theory gives the modes in closed form: mode (m, n) has m
// half-waves along the width and n along the height, its frequency grows
// as m^2 + (n * aspect)^2 (stiffness makes it go with the square of the wave
// number, not linearly as on a string), and its shape is
// sin(m pi x) * sin(n pi y). A 5 x 5 grid of modes is computed from that
// formula at compile time with two nested par.
//
// The amplitude of each mode is the product of its shape at the strike
// point and at the pickup point: a mode with a node line under the stick is
// not excited, and one with a node line under a pickup is not heard there.
// Two pickups at mirrored positions give a stereo image of the plate.
// Higher modes decay faster. The aspect ratio changes the spacing of the
// modes, from clustered (square plate, many degenerate pairs) to spread.
//
// Signal flow: gate -> strike pulse -> 25 mode resonators -> two weighted
//              sums (left and right pickups) -> stereo out
// Techniques: nested par over (m, n), mode frequencies computed from a
// formula, fi.tf2 band-pass resonators built from pole radius and angle,
// per-output weights with <: and :>, modes above Nyquist muted.

declare name "Rectangular Plate";
declare description "Modal simply-supported rectangular plate, 5x5 modes from the Kirchhoff formula, stereo pickups";
declare category "physical-models/percussion-modal";
declare tags "plate, modal synthesis, kirchhoff, modes, metal, stereo, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 110, 30, 800, 0.01);   // mode (1, 1)
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

aspect  = hslider("[0]Aspect ratio", 1.3, 1, 3, 0.01);
strikeX = hslider("[1]Strike x", 0.31, 0.05, 0.95, 0.01);
strikeY = hslider("[2]Strike y", 0.27, 0.05, 0.95, 0.01);
decay   = hslider("[3]Decay [unit:s]", 3, 0.3, 10, 0.01);
pickupX = hslider("[4]Pickup spread", 0.2, 0.05, 0.45, 0.01);

M = 5;
N = 5;

// frequency of mode (m, n), relative to mode (1, 1)
modeFreq(m, n) = freq * (m * m + (n * aspect) ^ 2) / (1 + aspect ^ 2);
shape(m, n, x, y) = sin(m * ma.PI * x) * sin(n * ma.PI * y);

// band-pass resonator (1 - z^-2) / (1 - 2r cos(w) z^-1 + r^2 z^-2), whose
// impulse response starts at amplitude 1
resonator(f, t60) = fi.tf2(0.5, 0, -0.5, 0 - 2 * r * cos(w), r * r)
with {
    w = 2 * ma.PI * min(f, 0.49 * ma.SR) / ma.SR;
    r = 0.001 ^ (1 / (t60 * ma.SR));
};

// one mode, sent to the left and right pickups
mode(m, n) = resonator(f, t60) * strikeGain <: *(shape(m, n, pickupL, 0.6)),
                                               *(shape(m, n, pickupR, 0.4))
with {
    f = modeFreq(m, n);
    t60 = decay * sqrt(freq / f);                       // high modes die first
    strikeGain = shape(m, n, strikeX, strikeY) * (f < 0.45 * ma.SR) / sqrt(m * n);
    pickupL = 0.5 - pickupX;
    pickupR = 0.5 + pickupX;
};

plate = _ <: par(m, M, par(n, N, mode(m + 1, n + 1))) :> _, _;

// strike: a raised-cosine force pulse of unit area, 1 ms long or a quarter
// period of mode (1, 1) for small plates
strike = (1 - cos(2 * ma.PI * age / width)) * (age < width) * gain / width
with {
    width = ma.SR * min(0.001, 0.25 / freq);
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
};

process = strike : plate : *(0.3), *(0.3);
