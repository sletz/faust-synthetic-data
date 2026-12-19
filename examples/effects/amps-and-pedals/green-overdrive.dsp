// Green overdrive pedal
// A model, simplified to its main ideas, of the classic green overdrive pedal
// circuit built around a dual op-amp. Its clipping stage is a non-inverting
// op-amp with two diodes in its feedback loop, and a resistor and a capacitor
// to ground that set a high-pass corner near 720 Hz. Two consequences give the
// pedal its famous "mid hump":
// - only the frequencies above the corner are amplified and clipped; the bass
//   passes at unity gain, which keeps the sound tight;
// - the clean signal is always added to the clipped one (the op-amp output is
//   the input plus the voltage across the diodes), so the attack stays clear.
// A small capacitor across the drive potentiometer limits the bandwidth of the
// gain stage more as the drive goes up. A tone stage (fixed treble roll-off,
// then a variable low-pass) and a level control follow.
//
// Signal flow: input -> 720 Hz high-pass -> gain (drive) -> gain-dependent
//   low-pass -> soft diode clipping -> + clean input -> fixed 6 kHz roll-off
//   -> tone low-pass (800 Hz to 8 kHz) -> level
// Techniques: fi.highpass and fi.lowpass (first order, like RC networks),
// gain and corner frequencies computed from the resistor and capacitor values,
// aa.tanh1 (anti-aliased tanh) as the diode pair, si.smoo on the knobs.

declare name "Green Overdrive";
declare description "Classic green overdrive pedal: mid-focused soft clipping added to the clean signal, tone and level";
declare category "effects/amps-and-pedals";
declare tags "overdrive, pedal, guitar, op-amp, diode, mid hump, tone, soft clipping";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

drive = hslider("[0]Drive", 0.5, 0, 1, 0.01) : si.smoo;
tone  = hslider("[1]Tone", 0.5, 0, 1, 0.01) : si.smoo;
level = hslider("[2]Level [unit:dB]", -10, -40, 6, 0.1) : ba.db2linear : si.smoo;

// Component values of the clipping stage
rDrive = drive * 500e3 + 51e3;   // drive potentiometer + series resistor (ohm)
rGnd   = 4.7e3;                  // resistor to ground, with...
cGnd   = 0.047e-6;               // ...this capacitor: high-pass corner
cFb    = 51e-12;                 // capacitor across the feedback resistors

hpCorner   = 1 / (2 * ma.PI * rGnd * cGnd);    // about 720 Hz
stageGain  = rDrive / rGnd;                    // 11 to 117 above the corner
fbLowpass  = 1 / (2 * ma.PI * rDrive * cFb);   // 61 kHz down to 5.7 kHz
diodeLevel = 0.5;                              // clipped voltage, normalized

// The voltage across the diodes: amplified highs, softly limited
diodes = fi.highpass(1, hpCorner)
       : *(stageGain)
       : fi.lowpass(1, min(fbLowpass, 0.45 * ma.SR))
       : /(diodeLevel) : aa.tanh1 : *(diodeLevel);

clipStage = _ <: _, diodes : +;

// Tone: a fixed first-order roll-off, then a low-pass from 800 Hz to 8 kHz
toneStage = fi.lowpass(1, 6000) : fi.lowpass(1, 800 * pow(10, tone));

process = clipStage : toneStage : *(level);
