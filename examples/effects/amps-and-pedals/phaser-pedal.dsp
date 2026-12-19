// One-knob phaser pedal
// A compact guitar phaser in the spirit of the small orange stompboxes of
// the 1970s: two notches sweep slowly up and down the midrange, and a single
// Speed knob is nearly all there is. The Color switch adds feedback around
// the allpass chain, which deepens the notches and puts a vocal resonance
// between them, as the modified versions of those pedals do. Depth sets
// how much of the phase-shifted signal is mixed with the dry one (1 is the
// classic half-and-half mix, with the deepest notches); a footswitch
// bypasses the effect and clears it, so it starts afresh when engaged.
//
// Signal flow: input -> ba.bypass1(bypass switch,
//              pf.phaser2_mono(2 notches, LFO speed, depth, feedback))
//              -> output level -> output
// Techniques: pf.phaser2_mono with the notch count as a compile-time
// constant and the LFO phase at 0 (sine), a switch choosing between two
// feedback values with select2, ba.bypass1 for the bypass footswitch.

declare name "Phaser Pedal";
declare description "Mono two-notch phaser stompbox with speed, depth, color (feedback) switch and bypass";
declare category "effects/amps-and-pedals";
declare tags "phaser, pedal, stompbox, guitar, allpass, bypass, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

NOTCHES = 2;   // a four-stage phaser has two notches

speed  = hslider("[0]Speed [unit:Hz] [scale:log]", 0.5, 0.05, 8, 0.01);
depth  = hslider("[1]Depth", 1, 0, 1, 0.01) : si.smoo;
color  = checkbox("[2]Color [tooltip:adds feedback for a deeper, vocal sweep]");
level  = hslider("[3]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;
bypass = checkbox("[4]Bypass");

feedback = select2(color, 0, 0.55) : si.smoo;

// first notch swept between 250 Hz and 2 kHz, the second three times higher
phaser = pf.phaser2_mono(NOTCHES, 0, 300, 250, 3, 2000, speed, depth, feedback, 0);

process = ba.bypass1(bypass, phaser) : *(level);
