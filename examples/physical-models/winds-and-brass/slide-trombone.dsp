// Slide trombone
// A monophonic trombone on top of pm.brassModel, the lip-reed brass model of
// the physmodels library: the player's lips are a mass-spring valve
// (pm.brassLipsTable) driven by the mouth pressure and coupled to a tube
// waveguide that ends with a bell filter. The lips oscillate at a resonance
// of the tube near their own tension.
//
// A real trombone has a fixed bell section and a slide: each of the seven
// slide positions lengthens the tube enough to lower every note by one more
// semitone, and the player selects one of the natural partials (2nd to 8th)
// of the harmonic series by the lip tension. Here the partial is chosen with
// a slider and the slide position is continuous: moving it lengthens the
// tube smoothly, which gives the glissando that only a trombone can play.
// The tube length handed to pm.brassModel comes from pm.f2l of the target
// frequency, the library's own tuning relation. Blowing harder (Breath)
// makes the tone brassier and rougher and raises the pitch by a few cents.
//
// Signal flow: gate -> breath (envelope, vibrato, noise) -> pm.brassModel
//              (lips, tube, bell, mute) -> out
// Techniques: pm. library brass model, pitch from a harmonic series and a
// continuous slide, si.smooth in the log-frequency domain with a slide-speed
// time constant, pm.blower
// for breath noise and vibrato.

declare name "Slide Trombone";
declare description "Monophonic trombone from pm.brassModel with a continuous slide and natural partials";
declare category "physical-models/winds-and-brass";
declare tags "trombone, brass, lips, slide, glissando, waveguide, physmodels";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate      = button("[0]gate");
partial   = hslider("[1]Partial", 3, 2, 8, 1);
slide     = hslider("[2]Slide position", 1, 1, 7, 0.01);
slideTime = hslider("[3]Slide speed [unit:s]", 0.08, 0.005, 0.5, 0.001);
breath    = hslider("[4]Breath", 0.5, 0.35, 0.8, 0.01) : si.smoo;
mute      = hslider("[5]Mute", 0.5, 0.1, 0.9, 0.01) : si.smoo;

// The lip tension stays at 0.5: pm.brassModel is tuned for it, and moving it
// makes the lips lock onto another resonance of the tube (or none). Here the
// partial is chosen by the tube length instead, so the pitch stays exact.
lips = 0.5;

pedal = 58.27;   // Bb1, the pedal note of a tenor trombone in first position

// first position plays the partials of Bb; each position is a semitone
// lower. The smoothing acts on the semitones below first position (0 at
// start-up, so the first note does not glide in) and on the partial, both in
// the log domain, so a glissando is even across the range.
semitonesDown = (slide - 1) : si.smooth(ba.tau2pole(slideTime));
partialLog = log(partial) : si.smooth(ba.tau2pole(0.01)) : max(log(2));
noteFreq = pedal * exp(partialLog) * 2 ^ (0 - semitonesDown / 12);

// breath: envelope, a little filtered noise and a slow vibrato
// blower(pressure, breathGain, breathCutoff, vibratoFreq, vibratoGain)
envelope = en.asr(0.04, 1, 0.12, gate);
pressure = pm.blower(envelope * breath, 0.05, 2000, 5, 0.004 * envelope);

process = pm.brassModel(pm.f2l(noteFreq), lips, mute, pressure) : *(2);
