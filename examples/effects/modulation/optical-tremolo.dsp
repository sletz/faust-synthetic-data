// Optical tremolo
// A lamp blinks in front of a photocell, a resistor that conducts when it is
// lit, and the photocell turns the volume down. This is the tremolo of many
// tube amplifiers and electric pianos. What gives it its shape is not the
// oscillator but the two slow parts after it:
//   - the lamp: a filament warms up and cools down, a neon bulb lights at once
//     above a threshold and stays dark under it;
//   - the photocell: it answers to light in a few milliseconds and forgets it
//     ten times more slowly.
// The volume therefore dips fast and comes back slowly, and a faster tremolo
// is also a shallower one, since the cell never has time to go dark.
//
// The cell is a conductance, which is what the light changes: G = Gmax L^0.8.
// It shunts the signal to ground after a series resistor, and the gain of that
// divider is 1 / (1 + Rs G). Written with the conductance rather than the
// resistance, darkness is G = 0 and nothing is divided by zero.
//
// With Stereo, a second lamp blinks half a period later for the right channel:
// the sound goes from one side to the other, as in a suitcase piano.
//
// Signal flow: phase -> lamp drive -> bulb -> photocell conductance
//              -> divider gain, one per channel -> * input
// Techniques: si.onePoleSwitching for the two time constants, si.smooth for
// the filament, a circuit written with conductances, one function used for
// both channels with a phase offset.

declare name "Optical Tremolo";
declare description "Lamp and photocell tremolo: fast dip, slow recovery, filament or neon bulb, mono or in opposition on two channels";
declare category "effects/modulation";
declare tags "tremolo, photocell, optical, lamp, ldr, amplitude modulation, auto-pan, vintage";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate   = hslider("[0]Rate [unit:Hz]", 5.5, 0.5, 12, 0.01);
depth  = hslider("[1]Depth", 0.7, 0, 1, 0.01) : si.smoo;
neon   = nentry("[2]Lamp [style:menu{'Filament':0;'Neon':1}]", 0, 0, 1, 1);
stereo = checkbox("[3]Stereo");
fall   = hslider("[4]Cell recovery [unit:ms]", 35, 5, 200, 1) / 1000;
level  = hslider("[5]Level [unit:dB]", 0, -20, 12, 0.1) : ba.db2linear : si.smoo;

phase = os.lf_sawpos(rate);

// power given to the lamp, 0 to 1, at a point p of the cycle
drive(p) = 0.5 - 0.5 * cos(2 * ma.PI * p);

// light: a filament is slow and gives almost no light until it is hot; a neon
// bulb strikes at 60 % of the drive, and its light then follows the current
filament(x) = x : si.smooth(ba.tau2pole(0.012)) : ^(3);
bulb(x)     = max(0, x - 0.6) / 0.4 : sqrt;
light(p)    = select2(neon, filament(drive(p)), bulb(drive(p)));

// the cell: conductance times the series resistor, so that 0 is dark
RISE = 0.004;
cell(l) = l ^ 0.8 : si.onePoleSwitching(RISE, fall);

// a full light with the depth at 1 takes 26 dB away
shunt(p) = 1 / (1 + 19 * depth * depth * cell(light(p)));

process = *(shunt(phase) * level), *(shunt(ma.frac(phase + 0.5 * stereo)) * level);
