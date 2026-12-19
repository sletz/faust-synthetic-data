// Nylon-string guitar
// A polyphonic classical guitar built on the waveguide models of the
// physmodels library. Each voice is one nylon string: a bidirectional digital
// waveguide (pm.nylonGuitarModel) with the nut, the bridge filter and a body
// resonance, excited by a short burst of low-passed noise (pm.pluckString).
// The string is tuned by its length in meters: pm.f2l converts the MIDI
// frequency into the length that sounds at that pitch.
//
// A finger vibrato bends the length of the string a little once the note has
// started, as a guitarist does by rocking the finger on the fret; the vibrato
// depth grows in after the attack so that the pluck itself stays in tune.
//
// Signal flow: gate -> pm.pluckString (noise -> low-pass -> AR envelope)
//              -> pm.nylonGuitarModel(length, pluck position) -> out
// Techniques: pm. library waveguide string with its excitation, pm.f2l for
// tuning, a vibrato LFO faded in with en.asr.

declare name "Nylon Guitar";
declare description "Polyphonic nylon-string guitar from the physmodels waveguide models, with finger vibrato";
declare category "physical-models/strings";
declare tags "guitar, nylon, waveguide, plucked string, physmodels, polyphonic, vibrato";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 196, 60, 1000, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

pluckPos   = hslider("[0]Pluck position", 0.2, 0.05, 0.9, 0.01);
brightness = hslider("[1]Pluck brightness", 1, 0.3, 3, 0.01);
sharpness  = hslider("[2]Pluck sharpness", 1, 0.2, 3, 0.01);
vibDepth   = hslider("[3]Vibrato depth [unit:cents]", 8, 0, 40, 0.1);
vibRate    = hslider("[4]Vibrato rate [unit:Hz]", 5, 2, 8, 0.01);

// the vibrato fades in over half a second after the attack
vibrato = os.osc(vibRate) * vibDepth * en.asr(0.5, 1, 0.1, gate);
playedFreq = freq * 2 ^ (vibrato / 1200);
length = pm.f2l(playedFreq);

// excitation: pluckString(length, cutoff, maxFreq, sharpness, gain, trigger).
// Its noise is low-passed at 5 times the note, so low notes get much less
// energy: levelComp evens out the loudness across the neck. The energy of
// the burst also grows with its bandwidth (brightness) and its duration
// (sharpness): dividing by the square root of both keeps the level steady.
levelComp = 1000 / freq / sqrt(brightness * sharpness);
excitation = pm.pluckString(length, brightness, 1.5, sharpness, gain, gate) * levelComp;

process = excitation : pm.nylonGuitarModel(length, pluckPos) : *(0.4);
