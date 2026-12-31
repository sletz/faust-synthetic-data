// Conical-bore reed instrument (saxophone-like)
// A saxophone has a conical bore. Unlike the cylinder of the clarinet, a
// cone closed at its tip resonates at all the harmonics, like an open pipe,
// which gives the sax its fuller, brighter tone and lets it overblow to the
// octave. A cone is awkward to simulate with plain delay lines; a classic
// approximation (after G. Scavone and P. Cook's STK "Saxofony") places the
// reed part of the way along a cylinder instead of at its end. The bore is
// then two waveguide segments, one towards the bell and one towards a
// closed tip, and the reed sees the difference of their waves. The reed
// position changes the balance of the harmonics (a reed at a fraction 1/n of
// the bore weakens every n-th harmonic); the slider stays between 0.35 and
// 0.5, where the instrument speaks on its fundamental: closer to the tip it
// jumps to upper modes.
//
// The reed is the same pressure-controlled valve as in the clarinet: a
// clipped linear reed table gives the share of the pressure difference that
// is reflected; the rest lets the mouth pressure in.
//
// Signal flow: breath -> reed junction -> bell segment (round trip, low-pass,
//              inversion) and tip segment (round trip) -> back to the reed
// Techniques: a two-signal recursion with ~, two de.fdelay segments whose
// lengths share one period, a clipped linear reed table, en.adsr and a
// vibrato on the breath.

declare name "Conical Sax";
declare description "Saxophone-like reed instrument: reed placed along a two-segment bore to mimic a cone";
declare category "physical-models/winds-and-brass";
declare tags "saxophone, reed, conical bore, waveguide, wind, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 60, 1000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

reedPos   = hslider("[0]Reed position", 0.42, 0.35, 0.5, 0.01) : si.smoo;
stiffness = hslider("[1]Reed stiffness", 0.5, 0, 1, 0.01) : si.smoo;
noiseAmt  = hslider("[2]Breath noise", 0.08, 0, 0.4, 0.01);
vibDepth  = hslider("[3]Vibrato depth", 0.03, 0, 0.1, 0.001);

blowing = 0.55 + 0.35 * gain;
pressure = en.adsr(0.04, 0.05, 0.95, 0.1, gate) * blowing
         * (1 + noiseAmt * no.noise + vibDepth * os.osc(5.2));

// dp is mouth minus bore pressure here (positive while blowing), so the
// slope is positive; it is scaled by the blowing pressure, as in the
// clarinet example, so that every velocity and stiffness speaks
reedTable(dp) = max(-1, min(1, 0.7 + slope * dp))
with { slope = (0.2 + 0.1 * (1 - stiffness)) / blowing; };

// bell reflection: two-point average (half a sample), losses, inversion
bell = _ <: _, mem :> *(-0.95 * 0.5);

// one period = bell round trip + tip round trip (+ 2 samples of ~ and 0.5
// of the bell filter)
loopLen  = ma.SR / freq - 2.5;
bellLen  = loopLen * (1 - reedPos);
tipLen   = loopLen * reedPos;

// inputs: the waves just sent into the bell and tip segments (through ~)
sax(toBell, toTip) = newBell, newTip, reedP
with {
    fromBell = toBell : de.fdelay(4096, bellLen) : bell;
    fromTip  = toTip : de.fdelay(4096, tipLen);
    reedP = fromBell - fromTip;          // pressure seen by the reed
    dp = pressure - reedP;
    newTip = fromBell;                   // the bell wave carries on to the tip
    newBell = pressure - dp * reedTable(dp) - fromBell;
};

// the gain leaves room for chords: four loud notes stay below 1
process = sax ~ (_, _) : !, !, _ : fi.dcblocker : *(0.16);
