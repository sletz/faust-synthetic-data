// Euclidean rhythm generator with clock multipliers and dividers
// Three rhythm tracks, each spreading k hits as evenly as possible over n
// steps (Toussaint, "The Euclidean Algorithm Generates Traditional Musical
// Rhythms", 2005), each clocked by the master tempo multiplied or divided
// by its own ratio, and each playing a small percussion voice. With 3 hits
// over 8 steps the tresillo appears, 5 over 8 the cinquillo, 4 over 16 a
// four-on-the-floor kick.
//
// The even spreading uses the Bresenham line test instead of Bjorklund's
// recursive algorithm; both give the same pattern up to a rotation:
//   step s (rotated by r) is a hit  <=>  ((s + r) * k) mod n < k
// A hit fires a one-sample trigger at the start of its step.
//
// Each track has its own phase accumulator, counted in steps, advancing at
//   tempo / 60 * 4 * ratio   steps per second (sixteenth notes times ratio)
// so that the ratios /4, /3, /2, x1, x2, x3, x4 act as clock dividers and
// multipliers of the master clock.
//
// Signal flow: tempo -> 3 x (accumulator -> step -> Euclidean test
//              -> trigger -> kick, snare or hat voice) -> mix
// Techniques: integer arithmetic on the step index (int, %), triggers from
// the wrap of frac(position), par over the tracks with a voice chosen by
// pattern matching on the track number, en.ar envelopes, fi.bandpass and
// fi.highpass on noise.

declare name "Euclidean Rhythms";
declare description "Three-track Euclidean rhythm generator with clock ratios and percussion voices";
declare category "control";
declare tags "euclidean, rhythm, clock divider, clock multiplier, trigger, sequencer, drums";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tempo = hslider("[0]Tempo [unit:BPM]", 110, 40, 240, 0.1);
level = hslider("[1]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

// clock ratios offered by the menus, from /4 to x4
ratios = (0.25, 1/3, 0.5, 1, 2, 3, 4);

// controls of track t, with default values
controls(t, steps, hits, rot, ratio) = n, k, r, mult
with {
    n = hslider("h:[2]Tracks/v:Track %t/[0]Steps", steps, 1, 16, 1);
    k = hslider("h:[2]Tracks/v:Track %t/[1]Hits", hits, 0, 16, 1) : min(n);
    r = hslider("h:[2]Tracks/v:Track %t/[2]Rotation", rot, 0, 15, 1);
    choice = nentry("h:[2]Tracks/v:Track %t/[3]Clock [style:menu{'/4':0;'/3':1;'/2':2;'x1':3;'x2':4;'x3':5;'x4':6}]", ratio, 0, 6, 1);
    mult = ratios : ba.selectn(7, choice);
};

// one trigger per hit: n steps, k hits, rotation r, clock ratio mult
euclid(n, k, r, mult) = trigger
with {
    pos = (+(tempo / 60 * 4 * mult / ma.SR) : fmod(_, n)) ~ _;   // position in steps
    s = int(pos);
    hit = ((s + r) * k) % n < k;
    first = 1 - 1';                                   // 1 on the very first sample only
    newStep = (ma.frac(pos) < ma.frac(pos)') | first;  // the position entered a new step
    trigger = hit * newStep * (k > 0);
};

// the voices, chosen by pattern matching on the track number
voice(1, trig) = os.osc(50 + 120 * pitchEnv) * en.ar(0.001, 0.35, trig)
with { pitchEnv = en.ar(0.0005, 0.04, trig); };
voice(2, trig) = no.noise : fi.bandpass(1, 800, 3000) : *(en.ar(0.001, 0.15, trig) * 1.5);
voice(3, trig) = no.noise : fi.highpass(2, 7000) : *(en.ar(0.0005, 0.05, trig) * 0.8);

track(1) = controls(1, 16, 4, 0, 3) : euclid : voice(1);   // four on the floor
track(2) = controls(2, 8, 3, 2, 3) : euclid : voice(2);    // tresillo, rotated
track(3) = controls(3, 8, 5, 0, 4) : euclid : voice(3);    // cinquillo, twice as fast

process = par(t, 3, track(t + 1)) :> *(level * 0.6);
