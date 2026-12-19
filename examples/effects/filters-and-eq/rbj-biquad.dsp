// RBJ cookbook biquad
// One second-order filter that can be any of the eight classic types of
// Robert Bristow-Johnson's "Audio EQ Cookbook": low-pass, high-pass,
// band-pass, notch, all-pass, peaking, low shelf and high shelf. The
// coefficients of the eight types are computed from frequency, Q and gain,
// a selector picks one set, and a hand-written direct-form I biquad runs it.
//
// Signal flow: input -> biquad(b0, b1, b2, a1, a2) -> output gain -> output
//              frequency, Q, gain -> 8 coefficient sets -> selector -> biquad
// Techniques: the cookbook formulas (w0, alpha, A) written out, ba.selectbus
// to switch six-coefficient buses at run time, normalization by a0, a
// direct-form I biquad from primitives (mem for the input taps, the ~
// operator for the recursive taps), si.smoo on frequency and gain.

declare name "RBJ Cookbook Biquad";
declare description "Second-order filter with the eight RBJ cookbook responses written from their coefficients";
declare category "effects/filters-and-eq";
declare tags "filter, biquad, eq, cookbook, rbj, lowpass, highpass, shelf, peaking, notch";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

ftype = nentry("[0]Type [style:menu{'Low-pass':0;'High-pass':1;'Band-pass':2;'Notch':3;'All-pass':4;'Peaking':5;'Low shelf':6;'High shelf':7}]", 0, 0, 7, 1);
freq  = hslider("[1]Frequency [unit:Hz] [scale:log]", 1000, 20, 20000, 0.1) : si.smoo;
q     = hslider("[2]Q", 0.707, 0.1, 18, 0.001) : si.smoo;
gain  = hslider("[3]Gain [unit:dB] [tooltip:used by peaking and shelves]", 6, -24, 24, 0.1) : si.smoo;
level = hslider("[4]Output [unit:dB]", -3, -24, 12, 0.1) : ba.db2linear : si.smoo;

// --- cookbook intermediates -------------------------------------------------
w0    = 2 * ma.PI * min(freq, 0.49 * ma.SR) / ma.SR;
cw    = cos(w0);
alpha = sin(w0) / (2 * q);
A     = 10 ^ (gain / 40);   // square root of the linear gain
sA    = 2 * sqrt(A) * alpha;

// each type gives (b0, b1, b2, a0, a1, a2), not yet normalized
lowpass   = (1 - cw) / 2, 1 - cw, (1 - cw) / 2, 1 + alpha, -2 * cw, 1 - alpha;
highpass  = (1 + cw) / 2, -1 - cw, (1 + cw) / 2, 1 + alpha, -2 * cw, 1 - alpha;
bandpass  = alpha, 0, -alpha, 1 + alpha, -2 * cw, 1 - alpha;   // 0 dB at the peak
notch     = 1, -2 * cw, 1, 1 + alpha, -2 * cw, 1 - alpha;
allpass   = 1 - alpha, -2 * cw, 1 + alpha, 1 + alpha, -2 * cw, 1 - alpha;
peaking   = 1 + alpha * A, -2 * cw, 1 - alpha * A, 1 + alpha / A, -2 * cw, 1 - alpha / A;
lowshelf  = A * ((A + 1) - (A - 1) * cw + sA),
            2 * A * ((A - 1) - (A + 1) * cw),
            A * ((A + 1) - (A - 1) * cw - sA),
            (A + 1) + (A - 1) * cw + sA,
            -2 * ((A - 1) + (A + 1) * cw),
            (A + 1) + (A - 1) * cw - sA;
highshelf = A * ((A + 1) + (A - 1) * cw + sA),
            -2 * A * ((A - 1) + (A + 1) * cw),
            A * ((A + 1) + (A - 1) * cw - sA),
            (A + 1) - (A - 1) * cw + sA,
            2 * ((A - 1) - (A + 1) * cw),
            (A + 1) - (A - 1) * cw - sA;

// pick one six-coefficient bus, then divide everything by a0
coefficients = (lowpass, highpass, bandpass, notch, allpass, peaking, lowshelf, highshelf)
             : ba.selectbus(6, 8, ftype)
             : normalize
with {
    normalize(b0, b1, b2, a0, a1, a2) = b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0;
};

// direct-form I: y[n] = b0 x[n] + b1 x[n-1] + b2 x[n-2] - a1 y[n-1] - a2 y[n-2]
biquad(b0, b1, b2, a1, a2) = feedforward : (+ ~ feedback)
with {
    feedforward = _ <: *(b0), (mem : *(b1)), (mem : mem : *(b2)) :> _;
    // the ~ operator already delays by one sample: the input here is y[n-1]
    feedback    = _ <: *(-a1), (mem : *(-a2)) :> _;
};

// run the filter with the coefficients as signals: (b0, b1, b2, a1, a2, x)
filterWith(b0, b1, b2, a1, a2, x) = x : biquad(b0, b1, b2, a1, a2);

process = _ <: (coefficients, _) : filterWith : *(level);
