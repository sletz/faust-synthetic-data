// Clarinet (reed and cylindrical bore)
// A single-reed instrument written from the primitives. The bore is a
// cylinder closed at the mouthpiece and open at the bell: a pressure wave
// travels down, is inverted and low-passed by the bell, travels back and
// meets the reed. A closed-open tube resonates at odd harmonics only, which
// gives the hollow clarinet tone, and its period is two round trips, so the
// delay line holds half of the period.
//
// The reed is a pressure-controlled valve. The pressure difference across
// it (bore minus mouth) opens or closes it; the reed table turns that
// difference into a reflection coefficient, a straight line clipped to
// [-1, 1]: closed reed, full reflection; wide open, the mouth pressure goes
// through. The new wave sent into the bore is the mouth pressure plus the
// reflected part of the difference. A softer reed works further into its
// nonlinear region and the tone gets brighter.
//
// Signal flow: breath (envelope + noise + vibrato) -> reed junction
//              -> bore delay -> bell (average, inversion) -> back to the reed
// Techniques: a memoryless nonlinearity in a waveguide loop, a reed table
// written as a clipped line, half-period delay with exact tuning (the bell
// filter delays half a sample), en.adsr for the breath.
// After the clarinet model of J. O. Smith ("Efficient Simulation of the
// Reed-Bore and Bow-String Mechanisms", ICMC 1986) and P. Cook's STK.

declare name "Clarinet Reed";
declare description "Clarinet from primitives: reed table junction, cylindrical bore waveguide, bell filter";
declare category "physical-models/winds-and-brass";
declare tags "clarinet, reed, bore, waveguide, wind, odd harmonics, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 70, 1200, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

stiffness = hslider("[0]Reed stiffness", 0.5, 0, 1, 0.01) : si.smoo;
noiseAmt  = hslider("[1]Breath noise", 0.1, 0, 0.4, 0.01);
vibDepth  = hslider("[2]Vibrato depth", 0.02, 0, 0.1, 0.001);
vibRate   = hslider("[3]Vibrato rate [unit:Hz]", 5, 3, 8, 0.01);

// mouth pressure
blowing = 0.6 + 0.35 * gain;
pressure = en.adsr(0.03, 0.05, 0.95, 0.08, gate) * blowing
         * (1 + noiseAmt * no.noise + vibDepth * os.osc(vibRate));

// reed table: reflection coefficient as a function of the pressure
// difference across the reed, 0.7 + slope * dp, clipped to [-1, 1].
// Around the playing point (dp close to -blowing) the loop gain is about
// 0.95 * (0.7 + 2 * |slope| * blowing): it must exceed 1 for the reed to
// speak, while 0.7 + |slope| * blowing must stay below 1 or the reed stays
// shut. The slope is therefore set from the blowing pressure so that every
// stiffness and every velocity plays: a soft reed sits near the upper limit
// (bright, buzzy), a stiff one near the threshold (darker, purer).
reedTable(dp) = max(-1, min(1, 0.7 + slope * dp))
with { slope = 0 - (0.2 + 0.085 * (1 - stiffness)) / blowing; };

// bell: two-point average (half a sample of delay), losses, inversion
bell = _ <: _, mem :> *(-0.95 * 0.5);

halfPeriod = ma.SR / freq / 2;
boreLen = halfPeriod - 1 - 0.5;   // ~ (1 sample) and the bell (0.5)

// x: the wave leaving the bore, one sample ago (through ~)
clarinet(x) = toBore : de.fdelay(4096, boreLen)
with {
    back = x : bell;                  // wave arriving at the reed
    dp = back - pressure;
    toBore = pressure + dp * reedTable(dp);
};

// the gain leaves room for chords: four loud notes stay below 1
process = clarinet ~ _ : fi.dcblocker : *(0.27);
