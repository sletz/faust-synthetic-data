// Rain on water
// Each drop that falls on a pond traps a bubble of air, and the bubble rings:
// this is the sound of rain, more than the shock of the drop. A bubble of radius r
// sings at about 3/r hertz (Minnaert, 1933), 1 mm giving 3 kHz, and dies the
// sooner the smaller it is. As it rises to the surface its pitch goes up, the
// "plink" of water. The drops that are far away melt into a hiss.
//
// Nothing here is a recording or a filtered noise: sixteen bubbles, each a
// decaying sine, struck again and again by a sparse noise, which gives one
// impulse at a random time in each period. The height of the impulse draws the
// size of the bubble. The sixteen rates are all different, otherwise the
// sixteen would hear the same impulses.
//
// Signal flow: sparse noise -> radius, time since the impact -> rising,
//              decaying sine (x 16, each at its place) -> + distant rain -> stereo
// Techniques: no.sparse_noise as a random clock, ba.latch to keep the size of a
// drop, a counter reset by an event, physical formulas for pitch and decay, sum
// over voices with different rates.
//
// References: M. Minnaert, "On musical air-bubbles and the sounds of running
// water", 1933. K. van den Doel, "Physically based models for liquid sounds",
// ACM Transactions on Applied Perception 2(4), 2005.

declare name "Rain on Water";
declare description "Rain falling on a pond: ringing air bubbles with random sizes, rising in pitch, over a distant hiss";
declare category "generative";
declare tags "rain, water, bubble, minnaert, sparse noise, texture, ambience, physical model";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rain  = hslider("[0]Rain [unit:drops/s] [scale:log]", 40, 1, 400, 0.1);
small = hslider("[1]Smallest Bubble [unit:mm]", 0.6, 0.3, 2, 0.01) / 1000;
big   = hslider("[2]Largest Bubble [unit:mm]", 4, 2, 10, 0.01) / 1000;
rise  = hslider("[3]Rise [tooltip:how fast the bubbles come up, and their pitch with them]", 0.1, 0, 0.4, 0.001);
far   = hslider("[4]Distant Rain [unit:dB]", -30, -60, -10, 0.1) : ba.db2linear : si.smoo;
level = hslider("[5]Level [unit:dB]", -6, -40, 6, 0.1) : ba.db2linear : si.smoo;

N = 16;

bubble(i) = sin(2 * ma.PI * turns) * exp(0 - damping * t) * loudness
with {
    impulse = no.sparse_noise(rain / N * (0.8 + 0.4 * i / (N - 1)));
    hit = impulse != 0;
    t = (+(1 / ma.SR) : *(1 - hit) : min(1)) ~ _;       // seconds since the impact, up to 1

    // small bubbles are the most common: the radius grows with the square of a random number
    size = abs(impulse) ^ 2;
    r = small * (big / small) ^ size : ba.latch(hit) : max(0.0001);   // metres, kept until the next drop
    f0 = 3.26 / r;                                      // Hz
    damping = 0.13 / r + 0.0072 * r ^ (0 - 1.5);        // 1/s, heat and radiation
    turns = f0 * t * (1 + rise * damping * t / 2);      // the integral of f0 (1 + rise damping t)
    loudness = (r / big) ^ 1.5 : ba.latch(hit);
};

// each bubble keeps its place between the two sides
place(i) = _ <: *(sqrt(1 - x)), *(sqrt(x))
with { x = ((i * 7) % N + 0.5) / N; };

pond = par(i, N, bubble(i) : place(i)) :> _, _;

// thousands of drops, none of them heard alone
hiss = no.sparse_noise(2500), no.sparse_noise(3100) : par(c, 2, fi.bandpass(1, 1500, 7000) : *(far * 4));

process = pond, hiss :> par(c, 2, *(level));
