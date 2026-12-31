// Tonal balance meter
// Tells whether a mix is dark, thin or harsh. The sound is cut into the seven
// regions that engineers name (sub, bass, low mid, mid, high mid, presence,
// air), and each meter shows how far the region is above or below its share. The
// share is that of a pink noise, which has the same energy in every octave: an
// even mix reads close to 0 everywhere, whatever its loudness. Slope tilts this
// reference, since most music falls faster than a pink noise. The regions are
// not equally wide: 2 octaves count for twice the energy of 1.
//
// The audio passes through unchanged. Below -70 dB the meters rest at 0.
//
// Signal flow: input -> 7 bands -> energy of L + energy of R, averaged
//              -> divided by the total and by the expected share -> dB -> meters
// Techniques: an.analyzer with a list of crossovers of our own, an.ms_envelope_tau,
// numbers computed at compile time from the list (widths and centres in
// octaves), a list of bargraphs read with ba.take, attach.

declare name "Tonal Balance Meter";
declare description "Seven-region tonal balance meter: energy of each region against that of a pink or tilted reference";
declare category "analysis";
declare tags "tonal balance, spectrum, mixing, pink noise, filter bank, bargraph, metering";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

average = hslider("[0]Average [unit:s]", 3, 0.3, 15, 0.1);
slope   = hslider("[1]Slope [unit:dB/oct] [tooltip:of the reference, 0 for a pink noise]", 0, -6, 3, 0.1);

edges  = (20, 60, 250, 500, 2000, 4000, 8000, 20000);
N      = ba.count(edges) - 1;
splits = par(k, N - 1, ba.take(k + 2, edges));   // all but the two ends

meters = (vbargraph("h:[2]Balance/[0]Sub [unit:dB]", -18, 18), vbargraph("h:[2]Balance/[1]Bass [unit:dB]", -18, 18),
          vbargraph("h:[2]Balance/[2]Low Mid [unit:dB]", -18, 18), vbargraph("h:[2]Balance/[3]Mid [unit:dB]", -18, 18),
          vbargraph("h:[2]Balance/[4]High Mid [unit:dB]", -18, 18), vbargraph("h:[2]Balance/[5]Presence [unit:dB]", -18, 18),
          vbargraph("h:[2]Balance/[6]Air [unit:dB]", -18, 18));

// what the reference has in region k: its width in octaves, times the mean of the
// tilted energy between its two ends (Simpson's rule); octaves count from 1 kHz
expected(k) = (high - low) * (tilt(low) + 4 * tilt((low + high) / 2) + tilt(high)) / 6
with {
    low  = ma.log2(ba.take(k + 1, edges) / 1000);
    high = ma.log2(ba.take(k + 2, edges) / 1000);
    tilt(octave) = ba.db2linear(slope * octave) ^ 2;
};
reference = sum(k, N, expected(k));

// energy of each region, from the lowest to the highest (the bank gives the highest first)
energies = an.analyzer(3, splits) : par(k, N, an.ms_envelope_tau(average)) : ro.cross(N);

// decibels between what region k has and what it should have
deviation(k, total, energy) = 10 * log10(max(1e-12, energy / max(1e-12, total)) / (expected(k) / reference))
                            * (total > 1e-7);

show = si.bus(N) <: (si.bus(N) :> _ <: si.bus(N)), si.bus(N)
     : ro.interleave(N, 2)
     : par(k, N, deviation(k) : max(-18) : min(18) : ba.take(k + 1, meters)) :> _;

process(l, r) = attach(l, balance), r
with { balance = (l : energies), (r : energies) :> si.bus(N) : show; };
