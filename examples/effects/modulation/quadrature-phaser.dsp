// Quadrature stereo phaser
// A phaser whose two channels are swept by the same LFO a quarter of a cycle
// apart (sine on the left, cosine on the right): the notches of one side
// are always a quarter of a sweep ahead of the other's, and the sound seems
// to turn around the listener.
// The LFO moves the first notch between Sweep low and Sweep high; the others
// follow at a constant frequency ratio (Notch spacing), up to near Nyquist.
// A mode menu chooses the classic sum of dry and phase-shifted signal, the
// inverted sum (the notches become peaks and the bass thins out), or
// vibrato: the phase-shifted signal alone, a pitch wobble without notches.
//
// Signal flow: L,R -> pf.phaser2_stereo (allpass chain with feedback, LFO
//              sine/cosine) -> output level -> L,R
// Techniques: pf.phaser2_stereo with signal controls, the notch count as a
// compile-time constant, depth and inversion derived from one mode menu
// (depth 1 for phasing, 2 for vibrato), ba.selectn on constant lists.
// Reference: J. O. Smith, "An Allpass Approach to Digital Phasing and
// Flanging", ICMC 1984.

declare name "Quadrature Phaser";
declare description "Stereo phaser with notches in geometric spacing, sine/cosine LFOs, inverted and vibrato modes";
declare category "effects/modulation";
declare tags "phaser, stereo, quadrature, allpass, vibrato, notch, lfo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

NOTCHES = 6;   // number of notches: a constant, it sets the length of the allpass chain

mode     = nentry("[0]Mode [style:menu{'Phaser':0;'Inverted':1;'Vibrato':2}]", 0, 0, 2, 1);
rate     = hslider("[1]Rate [unit:Hz] [scale:log]", 0.3, 0.02, 8, 0.01);
low      = hslider("[2]Sweep low [unit:Hz] [scale:log] [tooltip:lowest position of the first notch]", 150, 40, 1000, 1) : si.smoo : max(40);
high     = hslider("[3]Sweep high [unit:Hz] [scale:log] [tooltip:highest position of the first notch]", 1800, 300, 5000, 1) : si.smoo : max(300);
spacing  = hslider("[4]Notch spacing [tooltip:frequency ratio between adjacent notches]", 1.6, 1.1, 2.5, 0.01) : si.smoo : max(1.1);
width    = hslider("[5]Notch width [unit:Hz] [scale:log]", 120, 20, 1000, 1) : si.smoo : max(20);
feedback = hslider("[6]Feedback", 0.4, -0.9, 0.9, 0.01) : si.smoo;
level    = hslider("[7]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

// mode -> (depth, invert): phaser = (1, 0), inverted = (1, 1), vibrato = (2, 0)
depth  = ba.selectn(3, mode, (1, 1, 2));
invert = ba.selectn(3, mode, (0, 1, 0));

process = pf.phaser2_stereo(NOTCHES, width, low, spacing, high, rate, depth, feedback, invert)
        : par(c, 2, *(level));
