// Flute (air jet and bore)
// A flute written from the primitives. The player's breath, a steady
// pressure with a little turbulence noise and a vibrato, blows across the
// embouchure hole. The air jet takes some time to cross the hole (the jet
// delay) and then hits the edge of the hole, where it is deflected inside or
// outside the bore: a sigmoid-like nonlinearity, here the cubic x^3 - x
// clipped to [-1, 1]. Inside, the bore is a delay line closed by a low-pass
// reflection at the open end. Part of the reflected wave disturbs the jet
// again: this feedback is what makes the jet oscillate at a resonance of the
// bore.
//
// The ratio of jet delay to bore delay matters: it pulls the pitch a little
// and colours the tone, and a jet much shorter than here (below about 0.35
// of the bore) favours the upper resonances: the flute overblows to the
// octave. The slider stays in the range where the note is the fundamental.
//
// Signal flow: breath (envelope, noise, vibrato) -> (- reflection) -> jet
//              delay -> cubic jet table -> (+ reflection) -> bore delay
//              -> open-end low-pass -> back to the jet and the bore
// Techniques: two delay lines in one recursion, a polynomial nonlinearity
// with clipping, an ADSR on the pressure, noise modulating the breath,
// tuning that subtracts the phase delay of the end filter.
// After the jet-driven flute model of P. Cook (Synthesis ToolKit) and the
// flute model in J. O. Smith, Physical Audio Signal Processing.

declare name "Flute Jet";
declare description "Flute from primitives: breath, jet delay, cubic jet nonlinearity and a bore waveguide";
declare category "physical-models/winds-and-brass";
declare tags "flute, jet, bore, waveguide, wind, breath, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 440, 130, 2000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

jetRatio = hslider("[0]Jet ratio", 0.45, 0.4, 0.6, 0.01) : si.smoo;
noiseAmt = hslider("[1]Breath noise", 0.15, 0, 0.5, 0.01);
vibDepth = hslider("[2]Vibrato depth", 0.03, 0, 0.1, 0.001);
vibRate  = hslider("[3]Vibrato rate [unit:Hz]", 5, 3, 8, 0.01);

// ---------- breath ----------
pressure = en.adsr(0.05, 0.1, 0.9, 0.12, gate) * (1.0 + 0.3 * gain);
breath = pressure * (1 + noiseAmt * no.noise + vibDepth * os.osc(vibRate));

// ---------- tube ----------
endPole = 0.7;                       // one-pole low-pass of the open end
w = 2 * ma.PI * freq / ma.SR;
// the reflection is also DC-blocked: the jet only feels the acoustic part
dcPole = 0.995;
dcBlock = _ <: _, mem :> - : + ~ *(dcPole);    // (1 - z^-1) / (1 - p z^-1)
openEnd = *(1 - endPole) : + ~ *(endPole) : dcBlock;
// phase delay of both filters at the note: the low-pass delays, the DC
// blocker leads (a lot, in the bass)
endDelay = atan2(endPole * sin(w), 1 - endPole * cos(w)) / w
         - ((ma.PI - w) / 2 - atan2(dcPole * sin(w), 1 - dcPole * cos(w))) / w;

// The note does not sound at the round trip of the bore: the jet path adds
// its own delay and the two paths pull the oscillation between them. The
// ratio of the period played to the bore loop was measured (jet ratio 0.4
// to 0.6, C3 to F#6, 44.1 kHz) and fitted by a polynomial in the jet ratio
// and the log of the period; the bore loop is scaled by its inverse.
period = ma.SR / freq;
pullRatio = 0.66182 + 0.66346 * jetRatio - 0.32521 * jetRatio ^ 2
          + (0.00724 + 0.02341 * jetRatio) * log(period);
boreLoop = period / pullRatio;
boreLen = boreLoop - 1 - endDelay;          // ~ takes the last sample
jetLen  = boreLen * jetRatio;

jetTable(x) = max(-1, min(1, x * x * x - x));

// x: the bore output one sample ago (through ~)
flute(x) = boreIn : de.fdelay(4096, boreLen)
with {
    refl   = x : openEnd;
    jetIn  = breath - 0.5 * refl;
    jetOut = jetIn : de.fdelay(4096, jetLen) : jetTable;
    boreIn = jetOut + 0.5 * refl;
};

// the gain leaves room for chords: four loud notes stay below 1
process = flute ~ _ : fi.dcblocker : *(0.13);
