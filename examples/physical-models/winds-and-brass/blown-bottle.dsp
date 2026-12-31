// Blown bottle
// Blowing across the neck of a bottle: the air in the bottle is a Helmholtz
// resonator (the air in the neck is a mass, the air in the body a spring),
// which has a single strong resonance and almost no overtones. The breath
// becomes a jet that is pushed in and out of the neck by the pressure inside
// the bottle; the jet's response is nonlinear and fed back, so the resonator
// is kept oscillating, with a lot of turbulence noise around the tone.
//
// The resonator is one two-pole filter written from the primitives. The jet
// is the cubic x^3 - x clipped to [-1, 1], driven by the difference between
// the breath pressure and the pressure in the bottle. The turbulence noise
// is modulated by the breath, so it breathes with the note.
//
// Signal flow: breath (envelope, vibrato) -> pressure difference -> jet
//              nonlinearity (+ noise) -> Helmholtz resonator -> back to the
//              difference; output = DC-blocked pressure difference
// Techniques: a two-pole resonator written with ~ (coefficients from the
// pole radius and angle), a polynomial nonlinearity, noise scaled by the
// breath, a monophonic voice per MIDI note with [nvoices].
// After the blown-bottle model of P. Cook's Synthesis ToolKit (BlowBotl).

declare name "Blown Bottle";
declare description "Helmholtz resonator kept oscillating by a nonlinear, noisy air jet";
declare category "physical-models/winds-and-brass";
declare tags "bottle, helmholtz, resonator, jet, breath noise, wind, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 440, 80, 1500, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

noiseAmt  = hslider("[0]Breath noise", 0.25, 0, 0.6, 0.01);
damping   = hslider("[1]Bottle damping", 0.5, 0, 1, 0.01) : si.smoo;
vibDepth  = hslider("[2]Vibrato depth", 0.02, 0, 0.1, 0.001);

breath = en.adsr(0.06, 0.1, 0.9, 0.15, gate) * (0.9 + 0.2 * gain)
       * (1 + vibDepth * os.osc(5.5));

// Helmholtz resonator: poles at radius r and angle w, zeros at DC and
// Nyquist (numerator 1 - z^-2, so no DC can build up in the loop), unity
// gain at w. The one-sample delay of the feedback loop pulls the
// oscillation below the resonance, by about tan(w) * bandwidth / 2 in
// radians: the resonator is tuned that much higher.
resonator = (_ <: _, @(2) : -) : *(g) : + ~ (_ <: *(2 * r * cos(w)), (mem : *(0 - r * r)) :> _)
with {
    w0 = 2 * ma.PI * freq / ma.SR;
    bandwidth = freq / (40 - 32 * damping);      // Hz, Q from 40 to 8
    bw = 2 * ma.PI * bandwidth / ma.SR;          // radians per sample
    w = w0 + bw / 2 * tan(w0);
    r = exp(0 - ma.PI * bandwidth / ma.SR);
    // gain of the filter at w, inverted for unity peak
    g = (1 - r) * sqrt(1 - 2 * r * cos(2 * w) + r * r) / (2 * sin(w));
};

jetTable(x) = max(-1, min(1, x * x * x - x));

// x: the pressure in the bottle one sample ago (through ~)
bottle(x) = (breath + turbulence - jetTable(dp) * dp) : resonator, dp
with {
    dp = breath - x;
    turbulence = noiseAmt * breath * no.noise;
};

// the gain leaves room for chords: four loud notes stay below 1
process = bottle ~ _ : !, _ : fi.dcblocker : *(0.16);
