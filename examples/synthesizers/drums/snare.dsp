// Snare drum
// A snare made of two parts: the drum head, two resonant modes struck by a
// short impulse (the first two modes of a membrane, tuned together), and the
// snare wires, white noise through a band-pass filter with its own decay.
// The "Snappy" control balances wires against head, and the head pitch bends
// down slightly at the start of each hit as a real head does when struck hard.
//
// Signal flow: gate -> rising edge -> two mode filters (head)
//                                  -> noise * envelope -> band-pass (wires)
//              head + wires -> soft clip -> output
// Techniques: ba.impulsify, pm.modeFilter as resonant modes excited by a
// short pulse, en.ar for the wire envelope, fi.highpass and fi.lowpass to
// shape the noise band, ma.tanh as a gentle limiter.

declare name "Snare";
declare description "Snare drum: two resonant head modes and band-passed noise wires";
declare category "synthesizers/drums";
declare tags "drum, snare, modes, noise, percussion";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate   = button("gate");
tune   = hslider("[0]Tune [unit:Hz] [scale:log]", 180, 100, 400, 0.1);
tone   = hslider("[1]Head Decay [unit:ms]", 180, 30, 800, 1) / 1000;
snappy = hslider("[2]Snappy", 0.6, 0, 1, 0.01);
wires  = hslider("[3]Wire Decay [unit:ms]", 220, 30, 800, 1) / 1000;
bright = hslider("[4]Brightness [unit:Hz] [scale:log]", 7000, 2000, 16000, 1);
level  = hslider("[5]Level", 0.7, 0, 1, 0.01) : si.smoo;

trig = gate : ba.impulsify;

// a short pulse (about 1 ms) rather than a single sample, for a fuller hit
strike = trig : max ~ *(ba.tau2pole(0.0005));

// pitch bend: up to 1.2 semitones above the tuning at the start of the hit
bend = 1 + 0.07 * (trig : max ~ *(ba.tau2pole(0.02)));

// first two modes of a circular membrane: ratio 1.59 between them
head = strike <: pm.modeFilter(tune * bend, tone, 1),
                 pm.modeFilter(tune * 1.59 * bend, tone * 0.7, 0.6)
     :> *(0.15);

snares = no.noise * en.ar(0.001, wires, trig)
       : fi.highpass(2, 1200) : fi.lowpass(2, bright);

process = head * (1 - 0.5 * snappy) + snares * snappy
        : ma.tanh : *(level);
