// Modulation matrix
// The panel of patch cables of a synthesizer, as four slots. Each slot names a
// source (an LFO, an envelope, the velocity...), a destination (pitch, cutoff,
// width, level, pan) and a depth, positive or negative. A destination receives
// the sum of the slots that point to it, so one source can move several
// things and several sources can move the same one.
//
// Every source is brought to a common scale, -1..1 or 0..1, and each
// destination has a unit of its own in which a sum makes sense: semitones for
// the pitch, octaves for the cutoff, decibels for the level. The depth of a
// slot then means the same thing whatever the source. This is what makes a
// matrix of any source to any destination usable.
//
// The slots are read at run time, so all the sources are always computed and
// every destination tests every slot: 4 x 5 comparisons, as one line of code.
//
// Signal flow: sources -> 4 slots (source -> depth) -> 5 sums, by destination
//              -> scaled -> saw and pulse voice -> low-pass -> level -> pan
// Techniques: sum over the slots with a comparison as a gate, ba.selectn over
// the list of sources, menus in nentry, controls numbered with %n and
// placed in groups by their path, a random value held for each note.

declare name "Modulation Matrix";
declare description "Four-slot modulation matrix, any of six sources to any of five destinations, on a subtractive voice";
declare category "control";
declare tags "modulation, matrix, routing, lfo, envelope, velocity, menu, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 2000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

// ---- sources
rate1 = hslider("h:[0]Sources/[0]LFO 1 rate [unit:Hz]", 0.4, 0.05, 20, 0.01);
rate2 = hslider("h:[0]Sources/[1]LFO 2 rate [unit:Hz]", 5.5, 0.05, 20, 0.01);
decay = hslider("h:[0]Sources/[2]Envelope decay [unit:s]", 0.5, 0.01, 5, 0.01);

noteOn = (gate > 0) & (gate' <= 0);
SOURCES = 7;
sourceValue(k) = 0,                                // 0: the slot is off
                 os.osc(rate1),                    // 1: LFO 1, -1..1
                 os.lf_triangle(rate2),            // 2: LFO 2, -1..1
                 en.adsr(0.004, decay, 0, 0.05, gate),  // 3: decaying envelope, 0..1
                 gain,                             // 4: velocity, 0..1
                 (no.noise : ba.sAndH(noteOn)),    // 5: random, one value per note
                 ma.log2(freq / 261.626) / 3       // 6: key, 0 at middle C, 1 three octaves up
               : ba.selectn(SOURCES, k);

// ---- slots
SLOTS = 4;
sourceDefault = (3, 2, 1, 5);
destDefault   = (2, 1, 3, 5);
depthDefault  = (0.6, 0.02, 0.4, 0.5);

slot(i, x) = hgroup("[1]Matrix", vgroup("[%i]Slot %n", x)) with { n = i + 1; };
slotSource(i) = slot(i, nentry("[0]Source [style:menu{'Off':0;'LFO 1':1;'LFO 2':2;'Envelope':3;'Velocity':4;'Random':5;'Key':6}]",
                               ba.take(i + 1, sourceDefault), 0, SOURCES - 1, 1)) : int;
slotDest(i)   = slot(i, nentry("[1]Destination [style:menu{'Pitch':1;'Cutoff':2;'Width':3;'Level':4;'Pan':5}]",
                               ba.take(i + 1, destDefault), 1, 5, 1)) : int;
slotDepth(i)  = slot(i, hslider("[2]Depth", ba.take(i + 1, depthDefault), -1, 1, 0.001)) : si.smoo;

// what destination d receives: the slots that point to it, added up
modulation(d) = sum(i, SLOTS, (slotDest(i) == d) * slotDepth(i) * sourceValue(slotSource(i)));

// ---- destinations, each in its unit; the range of a full depth is here
cutoff = hslider("h:[2]Voice/[0]Cutoff [unit:Hz][scale:log]", 700, 40, 12000, 1) : si.smoo;
width  = hslider("h:[2]Voice/[1]Pulse width", 0.5, 0.05, 0.95, 0.01) : si.smoo;

pitch     = freq * pow(2, modulation(1));                          // 1 octave
brightness = min(0.45 * ma.SR, max(30, cutoff * pow(2, 5 * modulation(2)))); // 5 octaves
duty      = max(0.05, min(0.95, width + 0.45 * modulation(3)));
loudness  = ba.db2linear(min(6, 24 * modulation(4)));              // 24 dB
position  = max(0, min(1, 0.5 + 0.5 * modulation(5)));

voice = (os.sawtooth(pitch) + os.pulsetrain(pitch, duty)) * 0.5
      : fi.resonlp(brightness, 2, 1)
      : *(gain * loudness * en.adsr(0.005, 0.2, 0.7, 0.2, gate));

// the gain leaves room for chords: four loud notes stay below 1
process = voice * 0.19 <: *(sqrt(1 - position)), *(sqrt(position));
