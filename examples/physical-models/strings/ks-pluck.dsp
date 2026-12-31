// Karplus-Strong pluck with pm.ks
// A polyphonic plucked string built on pm.ks, the Karplus-Strong string of
// physmodels.lib, which is a one-dimensional waveguide closed by an averaging
// reflection filter. pm.ks is tuned by a string length in meters: pm.f2l
// turns the note frequency into the length whose round trip at the speed of
// sound (340 m/s in the library) lasts one period, and pm.ks subtracts the
// delay of its own filters from it, so the pitch is right to about a cent.
// Its delay lines hold pm.maxLength (3 m) each way, a 6 m round trip: notes
// below about 57 Hz would stay at 57 Hz, so the frequency is kept above 60 Hz.
//
// The excitation is written here: a burst of noise exactly one period long,
// timed by ba.countdown from the note-on, low-passed more for soft notes than
// for loud ones, and filtered by a pick-position comb (the burst minus a copy
// of itself delayed by a fraction of the period), which removes the
// harmonics that have a node at the plucking point. The string's damping is
// pm.ks's own parameter; at note-off an exponential en.are release mutes it.
//
// Signal flow: note-on -> ba.countdown burst gate -> noise -> velocity
//              low-pass -> pick-position comb -> pm.ks(pm.f2l(freq), damping)
//              -> en.are release -> out
// Techniques: pm.ks, pm.f2l, ba.countdown as a one-shot timer in samples,
// a feedforward comb with de.delay, en.are with a near-instant attack.
// Reference: K. Karplus and A. Strong, "Digital Synthesis of Plucked-String
// and Drum Timbres", Computer Music Journal 7(2), 1983.

declare name "KS Pluck";
declare description "Polyphonic Karplus-Strong pluck on pm.ks, with a one-period noise burst, pick position and velocity brightness";
declare category "physical-models/strings";
declare tags "karplus-strong, plucked string, pm.ks, waveguide, pick position, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 60, 1500, 0.01) : max(60);   // MIDI may send lower notes
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

damping = hslider("[0]Damping [tooltip:smaller values ring longer]", 0.06, 0.005, 0.5, 0.001);
pickPos = hslider("[1]Pick Position [tooltip:fraction of the string from the bridge]", 0.15, 0.02, 0.5, 0.01);
bright  = hslider("[2]Brightness", 0.6, 0, 1, 0.01);
release = hslider("[3]Release [unit:s]", 0.15, 0.01, 2, 0.01);

period = ma.SR / freq;                        // samples per cycle

// a burst of white noise lasting one period, started by each note-on
noteOn = gate > gate';
burstOn = ba.countdown(int(period), noteOn) > 0;

// louder notes are brighter: the low-pass opens with gain and Brightness
cutoff = 300 + (bright * 0.5 + gain * 0.5) * 12000;

// pick position: a feedforward comb with a notch at every harmonic that has
// a node at the plucking point
pick = _ <: _, de.delay(4096, int(pickPos * period)) : -;

excitation = no.noise * burstOn * gain : fi.lowpass(1, cutoff) : pick;

string = pm.ks(pm.f2l(freq), damping, excitation);

// the gain leaves room for chords: four loud notes stay below 1
process = string * en.are(0.0005, release, gate) * 0.087 <: _, _;   // pm.ks reaches about 4 at full velocity
