// Sync sweep lead
// A polyphonic lead voice built on os.hs_phasor, the library's hard-syncing
// phasor. A master phasor runs at the note's frequency; each time it wraps,
// it resets a slave phasor that runs faster. The slave reads a sine table and
// also gives a sawtooth directly, and an envelope sweeps the slave/master
// ratio at each note: the classic "sync sweep" sound, here from a sine as
// well as from a saw. A synced sine has a strong fundamental at the master's
// pitch and a formant-like peak near the slave's frequency.
//
// Signal flow: freq -> os.phasor (master) -> wrap detector -> reset
//              freq * ratio(env) -> os.hs_phasor (slave) -> sine table / saw
//              -> mix -> key-tracked low-pass -> ADSR -> out
// Techniques: os.phasor and os.hs_phasor scaled to a table size, rdtable over
// os.sinwaveform, a wrap detected by comparing a phase with its previous
// sample, en.adsr for the amplitude and an exponential sweep of the ratio
// (a note-on pulse into a leaky integrator). The reset is sample-aligned, so
// high ratios alias a little; the low-pass tames it (hard-sync.dsp shows a
// sub-sample reset).

declare name "Sync Sweep Lead";
declare description "Polyphonic hard-sync lead: os.hs_phasor slave reading a sine table and a saw, with an enveloped sync ratio";
declare category "synthesizers/oscillators";
declare tags "hard sync, os.hs_phasor, phasor, wavetable, lead, polyphonic, envelope";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 2000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

ratio     = hslider("h:[0]Sync/[0]Ratio", 1.5, 1, 8, 0.01) : si.smoo;
sweep     = hslider("h:[0]Sync/[1]Sweep [tooltip:ratio added at the start of a note]", 3, 0, 8, 0.01);
sweepTime = hslider("h:[0]Sync/[2]Sweep Time [unit:s]", 0.6, 0.02, 4, 0.01);
blend     = hslider("h:[0]Sync/[3]Sine to Saw", 0.4, 0, 1, 0.01) : si.smoo;
cutoff    = hslider("h:[1]Tone/[0]Cutoff [tooltip:multiple of the note frequency]", 12, 1, 40, 0.1) : si.smoo;
attack    = hslider("h:[1]Tone/[1]Attack [unit:s]", 0.005, 0.001, 2, 0.001);
release   = hslider("h:[1]Tone/[2]Release [unit:s]", 0.3, 0.01, 4, 0.01);

N = 2048;   // sine table size

// master: phase in [0, 1); 1 on the sample where it starts a new cycle
master = os.phasor(1, freq);
newCycle = master < master';

// the ratio jumps up by Sweep at each note-on and decays exponentially back
// to Ratio: a one-sample note-on pulse into a leaky integrator
noteOn = gate > gate';
sweepEnv = noteOn : + ~ *(ba.tau2pole(sweepTime / 4)) : min(1);
slaveRatio = ratio + sweep * sweepEnv;

// slave: hard-synced phasor, as a table position and as a [0, 1) ramp
slavePos  = os.hs_phasor(N, freq * slaveRatio, newCycle);
slaveSine = rdtable(N, os.sinwaveform(N), int(slavePos));
slaveSaw  = 2 * slavePos / N - 1;

// the gain leaves room for chords: four loud notes stay below 1
voice = (1 - blend) * slaveSine + blend * slaveSaw * 0.7
      : fi.lowpass(2, min(18000, freq * cutoff))
      : *(en.adsr(attack, 0.3, 0.7, release, gate) * gain * 0.32);

process = voice <: _, _;
