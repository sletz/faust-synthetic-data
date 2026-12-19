// Sync lead
// A lead sound built on oscillator hard sync: a slave sawtooth is restarted
// at each cycle of a master oscillator that sets the pitch, and an envelope
// sweeps the slave's frequency upward at the start of each note. The pitch
// stays the same while the harmonics move, which gives the tearing, vocal
// attack of sync leads. The master sawtooth can be mixed in, and a
// state-variable low-pass filter tames the top.
//
// Signal flow: master phase -> wrap -> slave phase reset; slave frequency =
//              freq * (ratio + envelope sweep) -> sync saw (+ master saw)
//              -> SVF low-pass -> ADSR -> gain
// Techniques: the library phasors os.lf_sawpos (master) and
// os.lf_sawpos_reset (slave restarted when the master wraps); en.adsr for
// the sync sweep and the amplitude; fi.svf.lp; fi.dcblocker; a short
// one-pole glide with si.smooth on the ratio.

declare name "Sync Lead";
declare description "Polyphonic hard-sync lead with an envelope-swept slave oscillator and state-variable low-pass";
declare category "synthesizers/subtractive";
declare tags "hard sync, lead, sawtooth, envelope, svf, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 330, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

ratio     = hslider("[0]Sync Ratio", 1.5, 1, 6, 0.01) : si.smoo;
sweep     = hslider("[1]Sweep Amount", 3, 0, 8, 0.01) : si.smoo;
sweepTime = hslider("[2]Sweep Time [unit:s]", 0.4, 0.02, 3, 0.01);
masterMix = hslider("[3]Master Mix", 0.3, 0, 1, 0.01) : si.smoo;
cutoff    = hslider("[4]Cutoff [unit:Hz] [scale:log]", 5000, 200, 16000, 1) : si.smoo;
release   = hslider("[5]Release [unit:s]", 0.3, 0.01, 4, 0.01);

master = os.lf_sawpos(freq);
wrap   = master < master';    // 1 when the master starts a new cycle

sweepEnv   = en.adsr(0.002, sweepTime, 0, 0.1, gate);
slaveRatio = ratio + sweep * sweepEnv;
slave      = os.lf_sawpos_reset(freq * slaveRatio, wrap);

oscs = (2 * slave - 1) + masterMix * (2 * master - 1);

ampEnv = en.adsr(0.005, 0.3, 0.7, release, gate);

process = oscs * 0.2 : fi.dcblocker : fi.svf.lp(cutoff, 0.8) : *(ampEnv * gain);
