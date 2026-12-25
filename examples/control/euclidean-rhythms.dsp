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
// the wrap of frac(position), one environment for a track, whose start values
// and voice (a function) are replaced between brackets, en.ar envelopes,
// fi.bandpass and fi.highpass on noise.

declare name "Euclidean Rhythms";
declare description "Three-track Euclidean rhythm generator with clock ratios and percussion voices";
declare category "control";
declare tags "euclidean, rhythm, clock divider, clock multiplier, trigger, sequencer, drums";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

tempo = hslider("[0]Tempo [unit:BPM]", 110, 40, 240, 0.1);
level = hslider("[1]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

// clock ratios offered by the menus, from /4 to x4
ratios = (0.25, 1/3, 0.5, 1, 2, 3, 4);

// Track number t, as an environment. The program gives it the start values of
// its controls and its voice, a function of the trigger; `out` is its sound.
track(t) = environment {
    // steps, hits, rotation and clock (an index in `ratios`) are the start
    // values, without a default here: a track that forgets one does not compile
    n = hslider("h:[2]Tracks/v:Track %t/[0]Steps", steps, 1, 16, 1);
    k = hslider("h:[2]Tracks/v:Track %t/[1]Hits", hits, 0, 16, 1) : min(n);
    r = hslider("h:[2]Tracks/v:Track %t/[2]Rotation", rotation, 0, 15, 1);
    mult = ratios : ba.selectn(7, choice)
    with { choice = nentry("h:[2]Tracks/v:Track %t/[3]Clock [style:menu{'/4':0;'/3':1;'/2':2;'x1':3;'x2':4;'x3':5;'x4':6}]", clock, 0, 6, 1); };

    // one trigger per hit
    pos = (+(tempo / 60 * 4 * mult / ma.SR) : fmod(_, n)) ~ _;   // position in steps
    trigger = hit * newStep * (k > 0)
    with {
        hit = ((int(pos) + r) * k) % n < k;
        first = 1 - 1';                                    // 1 on the very first sample only
        newStep = (ma.frac(pos) < ma.frac(pos)') | first;  // the position entered a new step
    };

    out = voice(trigger);
};

// four on the floor
kick = track(1)[
    steps = 16; hits = 4; rotation = 0; clock = 3;
    voice(trig) = os.osc(50 + 120 * pitchEnv) * en.ar(0.001, 0.35, trig)
    with { pitchEnv = en.ar(0.0005, 0.04, trig); };
];
// tresillo, rotated
snare = track(2)[
    steps = 8; hits = 3; rotation = 2; clock = 3;
    voice(trig) = no.noise : fi.bandpass(1, 800, 3000) : *(en.ar(0.001, 0.15, trig) * 1.5);
];
// cinquillo, twice as fast
hat = track(3)[
    steps = 8; hits = 5; rotation = 0; clock = 4;
    voice(trig) = no.noise : fi.highpass(2, 7000) : *(en.ar(0.0005, 0.05, trig) * 0.8);
];

process = kick.out, snare.out, hat.out :> *(level * 0.6);
