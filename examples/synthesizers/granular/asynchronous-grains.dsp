// Asynchronous grain cloud
// Asynchronous granular synthesis in the manner described by Xenakis and
// Roads: short sine grains appear at random instants (a Poisson process
// whose average rate is the "Density"), each with a random frequency inside
// a band, a smooth bell-shaped envelope and a random stereo position. Low
// densities give sparse droplets, high densities a dense, buzzing cloud.
// Eight grain slots are used in turn, so up to eight grains can overlap; when
// the density asks for more, a new grain cuts the oldest one short.
//
// Signal flow: noise -> random onsets (probability density / SR per sample)
//              -> round-robin slot counter -> 8 slots: latch frequency and
//              pan -> sine with phase reset * raised-cosine envelope -> pan
//              -> sum -> stereo output
// Techniques: a Poisson trigger from white noise compared with a threshold,
// a round-robin counter with ~ and %, par over slots, ba.latch on each
// slot's own trigger, a per-slot "time since onset" counter, a raised-cosine
// envelope, sp.panner. Mostly written from the primitives.

declare name "Asynchronous Grains";
declare description "Asynchronous granular synthesis: sine grains at random instants, frequencies and positions";
declare category "synthesizers/granular";
declare tags "granular, asynchronous, poisson, sine grains, cloud, xenakis, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

density  = hslider("[0]Density [unit:grains/s] [scale:log]", 30, 1, 400, 0.1);
lowFreq  = hslider("[1]Low Frequency [unit:Hz] [scale:log]", 400, 50, 8000, 1);
highFreq = hslider("[2]High Frequency [unit:Hz] [scale:log]", 2400, 50, 8000, 1);
grainMs  = hslider("[3]Grain Duration [unit:ms]", 40, 2, 200, 0.1);
width    = hslider("[4]Stereo Width", 0.8, 0, 1, 0.01);
level    = hslider("[5]Level", 0.5, 0, 1, 0.01) : si.smoo;

S = 8;   // grain slots

// a new grain starts with probability density / SR at each sample
onset = (no.noises(2, 0) * 0.5 + 0.5) < (density / ma.SR);

// which slot receives the next grain: 0, 1, ..., S-1, 0, ...
slot = onset : (+ : %(S)) ~ _;

grain(k) = sin(2 * ma.PI * phase) * envelope : sp.panner(0.5 + 0.5 * width * pan)
with {
    trig = onset & (slot == k);
    hold(x) = x : ba.latch(trig);
    u = no.noises(2 * S + 1, k + 1) * 0.5 + 0.5;        // 0 to 1
    // log-uniform frequency between the two limits
    freq = hold(lowFreq * pow(highFreq / lowFreq, u));
    pan = hold(no.noises(2 * S + 1, S + k + 1));
    phase = (freq / ma.SR) : (+ : ma.frac) ~ *(1 - trig);
    // seconds since this slot's onset; stops counting once the grain is over
    age = (+(1 / ma.SR) : min(1)) ~ *(1 - trig) : *(1 - trig);
    x = age / (grainMs / 1000);
    envelope = (x < 1) * (0.5 - 0.5 * cos(2 * ma.PI * x)) * (age > 0);
};

// average number of overlapping grains sets a loudness compensation
normalize = 1 / sqrt(1 + min(density * grainMs / 1000, S));

process = par(k, S, grain(k)) :> par(c, 2, *(level * normalize) : ma.tanh);
