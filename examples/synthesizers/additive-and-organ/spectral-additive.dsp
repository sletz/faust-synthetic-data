// Additive synthesizer with spectral controls
// Thirty-two sine partials whose amplitudes are not set one by one but by a
// few global controls on the shape of the spectrum: a spectral tilt (how fast
// the amplitudes fall with the partial number, 1/n^tilt: tilt 1 gives a
// sawtooth-like spectrum, tilt 2 a triangle-like one), a balance between odd
// and even partials (odd only gives a square-like or clarinet-like tone), and
// an inharmonicity that stretches the upper partials as in a stiff string.
// The upper partials also decay faster than the lower ones, so the tone
// darkens as it fades. Partials above the Nyquist frequency are muted.
//
// Signal flow: freq -> 32 partials: frequency n*f*sqrt(1 + B*n^2), amplitude
//              n^-tilt * odd/even weight * own decay envelope -> sum
//              -> normalization -> gain
// Techniques: par(i, N, ...) and :> to sum the partials; per-partial
// constants computed from the index i; en.adsre per partial with a decay
// time scaled by the partial number; normalization by the square root of the
// sum of the squared amplitudes, computed with sum(i, N, ...); os.oscp with
// Schroeder's phases (1970) to keep the peak level low.

declare name "Spectral Additive";
declare description "32-partial additive synth with spectral tilt, odd/even balance, inharmonicity and partial-dependent decay";
declare category "synthesizers/additive-and-organ";
declare tags "additive, partials, spectrum, harmonics, inharmonicity, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 2000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

tilt     = hslider("h:[0]Spectrum/[0]Tilt", 1, 0, 3, 0.01) : si.smoo;
evenOdd  = hslider("h:[0]Spectrum/[1]Even Partials", 1, 0, 1, 0.01) : si.smoo;
inharm   = hslider("h:[0]Spectrum/[2]Inharmonicity", 0, 0, 0.002, 0.00001) : si.smoo;
decay    = hslider("h:[1]Envelope/[0]Decay [unit:s]", 3, 0.1, 15, 0.01);
sustain  = hslider("h:[1]Envelope/[1]Sustain", 0.4, 0, 1, 0.01);
darken   = hslider("h:[1]Envelope/[2]High Partials Decay", 0.6, 0, 1.5, 0.01);
release  = hslider("h:[1]Envelope/[3]Release [unit:s]", 0.5, 0.01, 6, 0.01);

N = 32;

partialFreq(n) = freq * n * sqrt(1 + inharm * n * n);

// spectral weight of partial n (n = 1 .. N)
weight(n) = n ^ (0 - tilt) * ba.if(n % 2 == 0, evenOdd, 1);

// keep partials below 0.45 * SR, fade them near the limit
belowNyquist(f) = max(0, min(1, (0.45 * ma.SR - f) / 500));

// Schroeder phases pi*n*(n-1)/N spread the partials' peaks over the cycle
// instead of letting them add up at the same instant (lower crest factor)
partial(n) = os.oscp(f, ma.PI * n * (n - 1) / N) * weight(n) * belowNyquist(f) * env
with {
    f = partialFreq(n);
    env = en.adsre(0.005, decay / n ^ darken, sustain, release, gate);
};

// overall level independent of the spectral settings
norm = 1 / sqrt(sum(i, N, weight(i + 1) ^ 2));

process = par(i, N, partial(i + 1)) :> *(norm * gain * 0.12);
