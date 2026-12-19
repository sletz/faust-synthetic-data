// Modal key walker
// A self-playing melody that wanders over two octaves of one of the seven
// church modes, with the pitch computed in piano key numbers. A slow contour
// (two LFOs at unrelated rates) is sampled at each step and turned into a
// scale degree 0 to 14; the degree becomes a number of semitones in the chosen
// mode, is added to a root piano key, and ba.pianokey2hz gives the frequency
// (key 49 is A4 = 440 Hz, key 40 is middle C).
//
// The scales are written with pattern matching: `majorStep` gives the
// semitones of each degree of the major scale and calls itself for the
// degrees above the octave, and the mode m is the major scale started on its
// m-th degree, so its intervals are majorStep(d + m) - majorStep(m).
// Pattern matching runs at compile time: the 7 x 15 intervals become
// constants, and the degree and mode chosen at run time select among them
// with ba.selectn.
//
// Signal flow: tempo -> step phasor -> sample the contour -> degree
//              -> interval in the mode -> root key + interval
//              -> ba.pianokey2hz -> triangle voice with an en.are envelope
// Techniques: case { } pattern matching with a recursive rule, par over
// compile-time constants, nested ba.selectn, ba.latch, ba.pianokey2hz,
// en.are on a gate made from the step phase.

declare name "Modal Key Walker";
declare description "Self-playing melody over two octaves of a church mode, from pattern-matched scales and piano key numbers";
declare category "control";
declare tags "pattern matching, scale, mode, piano key, melody, generative, ba.pianokey2hz";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

mode    = nentry("[0]Mode [style:menu{'ionian':0;'dorian':1;'phrygian':2;'lydian':3;'mixolydian':4;'aeolian':5;'locrian':6}]", 1, 0, 6, 1);
rootKey = nentry("[1]Root Key [tooltip:piano key number, 40 = middle C, 49 = A440]", 35, 1, 64, 1);
tempo   = hslider("[2]Tempo [unit:BPM]", 100, 30, 240, 0.1);
gateLen = hslider("[3]Gate Length [unit:%]", 50, 5, 100, 1) * 0.01;
release = hslider("[4]Release [unit:s]", 0.25, 0.01, 2, 0.01);
level   = hslider("[5]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

// semitones of degree n of the major scale, any number of octaves up
majorStep = case {
    (0) => 0;  (1) => 2;  (2) => 4;  (3) => 5;  (4) => 7;  (5) => 9;  (6) => 11;
    (n) => 12 + majorStep(n - 7);
};

// interval of degree d in mode m: the major scale read from its m-th degree
modeInterval(m, d) = majorStep(d + m) - majorStep(m);

// the run-time choice among the compile-time tables
interval(m, d) = par(i, 7, par(j, 15, modeInterval(i, j)) : ba.selectn(15, d)) : ba.selectn(7, m);

// step clock: a phasor at eighth notes
step = os.phasor(1, tempo / 60 * 2);
newStep = step < step';
gate = step < gateLen;

// the contour, sampled at each step and mapped to a degree 0..14
contour = 0.6 * os.osc(0.13) + 0.4 * os.lf_triangle(0.71);
degree = contour : ba.latch(newStep) : *(0.5) : +(0.5) : *(14.99) : int : max(0) : min(14);

key = rootKey + interval(mode, degree);
freq = ba.pianokey2hz(key) : attach(_, key : hbargraph("[6]Piano Key", 1, 88));

voice = os.triangle(freq) * en.are(0.004, release, gate);

process = voice * level <: _, _;
