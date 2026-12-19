// Hard-sync oscillator
// Two oscillators: a master that sets the pitch, and a slave sawtooth that
// runs faster and is restarted every time the master begins a new cycle.
// The slave's partial cycle at the end of each master period gives the
// bright, vocal "sync" sweep when the slave/master ratio moves. Here the
// ratio is swept by an LFO.
//
// Signal flow: master phasor -> wrap detection -> reset of the slave phasor
//              -> PolyBLEP-corrected slave saw -> level
// Techniques: two phase accumulators written with ~; the reset happens at
// the exact fractional time of the master's wrap (the slave restarts at
// (time since the wrap) * slave increment instead of 0, which removes the
// jitter of a sample-aligned reset); a PolyBLEP correction smooths the
// slave's own wraps; os.lf_triangle modulates the ratio. The jump at the
// reset itself is not corrected, so very high ratios still alias a little.

declare name "Hard Sync";
declare description "Master/slave hard-sync sawtooth with a sub-sample reset and an LFO-swept sync ratio";
declare category "synthesizers/oscillators";
declare tags "oscillator, hard sync, sawtooth, polyblep, phasor, lfo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

freq     = hslider("[0]Master Frequency [unit:Hz] [scale:log]", 110, 20, 2000, 0.01) : si.smoo;
ratio    = hslider("[1]Sync Ratio", 2.5, 1, 8, 0.01) : si.smoo;
lfoDepth = hslider("[2]Sweep Depth", 1.5, 0, 4, 0.01) : si.smoo;
lfoRate  = hslider("[3]Sweep Rate [unit:Hz]", 0.3, 0.01, 10, 0.01);
level    = hslider("[4]Level [unit:dB]", -14, -60, 0, 0.1) : ba.db2linear : si.smoo;

// master oscillator: phase in [0, 1) and its increment
masterInc = freq / ma.SR;
master = (+(masterInc) : ma.frac) ~ _;
wrapped = master < master';  // 1 on the sample where the master restarted

// slave increment: ratio swept by a triangle LFO, never below the master
slaveRatio = max(1, ratio + lfoDepth * os.lf_triangle(lfoRate));
slaveInc = masterInc * slaveRatio;

// slave phase: on a master wrap, restart at the phase the slave would have
// reached since the exact moment of the wrap (master / masterInc samples ago)
slave = step ~ _
with {
    step(prev) = select2(wrapped, ma.frac(prev + slaveInc), ma.frac(master / masterInc * slaveInc));
};

// PolyBLEP residual for the slave's own wraps (see polyblep-saw-square.dsp)
blep(t, dt) = ba.if(t < dt, 2 * a - a * a - 1, ba.if(t > 1 - dt, b * b + 2 * b + 1, 0))
with { a = t / dt; b = (t - 1) / dt; };

syncSaw = 2 * slave - 1 - blep(slave, slaveInc) * (1 - wrapped);

process = syncSaw : fi.dcblocker : *(level);
