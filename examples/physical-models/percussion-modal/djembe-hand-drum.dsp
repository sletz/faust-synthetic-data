// Djembe hand drum
// A playable djembe for a MIDI keyboard or pad controller, built on
// pm.djembe, the modal djembe of physmodels.lib (20 modes spaced 200 Hz apart
// above the fundamental, the higher ones dying faster, struck by a filtered
// noise burst). Each key is a drum tuned to its note. Velocity shapes the
// hit as a hand does: a harder hit is louder, lands nearer the edge (a
// brighter strike band) and is shorter (a crisper burst). Releasing the key
// can damp the skin, like a hand left on the drum for a muted stroke; a
// sustain setting of 1 lets every hit ring.
//
// Signal flow: gate -> pm.djembe(freq, position(vel), sharpness(vel), gain)
//              -> skin damping on release (en.are) -> body low-shelf
//              -> soft limiter -> out
// Techniques: pm.djembe triggered by the gate (it strikes once per note-on),
// velocity mapped to three strike parameters, an exponential en.are whose
// release time depends on a sustain control, a third-order fi.lowshelf for
// the body, ma.tanh to hold the loudest strikes.

declare name "Djembe Hand Drum";
declare description "Polyphonic MIDI djembe from pm.djembe with velocity-dependent strike and hand damping on release";
declare category "physical-models/percussion-modal";
declare tags "djembe, hand drum, pm.djembe, modal, percussion, velocity, polyphonic, midi";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 110, 30, 600, 0.01);
gain = hslider("gain", 0.8, 0, 1, 0.01);
gate = button("gate");

edge    = hslider("[0]Edge Bias [tooltip:moves every strike towards the edge]", 0.3, 0, 1, 0.01);
sustain = hslider("[1]Sustain [tooltip:0 damps the skin at key release, 1 lets it ring]", 0.6, 0, 1, 0.01);
body    = hslider("[2]Body [unit:dB]", 4, 0, 12, 0.1);
level   = hslider("[3]Level [unit:dB]", -3, -40, 6, 0.1) : ba.db2linear : si.smoo;

// velocity moves the strike towards the edge and shortens the burst
position  = min(1, edge + 0.6 * gain);
sharpness = 0.8 - 0.5 * gain;

drum = pm.djembe(freq, position, sharpness, gain, gate);

// a hand on the skin after release: fast damping when sustain is 0,
// a release long enough to let the modes ring out when it is 1
dampTime = 0.03 + sustain * 1.5;
damp = en.are(0.0001, dampTime, gate);

// pm.djembe averages its 20 modes, so its output is quiet: 3 x makeup. Its
// strike is a noise burst of about 1 ms, so two equal hits can differ by 20 dB:
// the limiter hardly touches the usual ones and keeps the strongest below 1
process = drum * damp * 3 : fi.lowshelf(3, body, 150) : ma.tanh : *(level) <: _, _;
