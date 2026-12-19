// Test signal generator
// The signals used to check and calibrate audio equipment and DSP code:
// a sine at any frequency, a logarithmic (exponential) sine sweep that
// repeats, white noise (flat spectrum), pink noise (equal energy per
// octave), an impulse train for impulse responses, and a naive (aliased)
// square for clipping tests. The level is set in dBFS; the signal can go to
// both channels, to one only, or to the right channel with its polarity
// inverted (a phase check). No inputs, two outputs.
//
// Signal flow: 6 generators -> ba.selectn -> level -> channel routing
// Techniques: os.osc, a sweep whose instantaneous frequency
// f1 * (f2 / f1)^(t / T) drives a phase accumulator (os.lf_sawpos accepts a
// varying frequency, so the phase stays continuous), no.noise and
// no.pink_noise, os.lf_imptrain, a square from the sign of a sine,
// nentry menus, si.smoo on the level, pattern matching for the routing.

declare name "Test Signal Generator";
declare description "Sine, log sweep, white and pink noise, impulse train and square at a calibrated dBFS level";
declare category "utilities";
declare tags "test signal, generator, sine sweep, white noise, pink noise, impulse, calibration";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

signal  = nentry("[0]Signal [style:menu{'Sine':0;'Log sweep':1;'White noise':2;'Pink noise':3;'Impulse train':4;'Square':5}]", 0, 0, 5, 1);
freq    = hslider("[1]Frequency [unit:Hz] [scale:log]", 1000, 20, 20000, 1);
sweepLo = hslider("[2]Sweep start [unit:Hz] [scale:log]", 20, 20, 1000, 1);
sweepHi = hslider("[3]Sweep end [unit:Hz] [scale:log]", 20000, 1000, 22000, 1);
sweepT  = hslider("[4]Sweep time [unit:s]", 5, 0.5, 30, 0.1);
rate    = hslider("[5]Impulse rate [unit:Hz]", 2, 0.5, 50, 0.1);
levelDb = hslider("[6]Level [unit:dBFS]", -18, -80, 0, 0.1);
routing = nentry("[7]Output [style:menu{'Both':0;'Left':1;'Right':2;'Right inverted':3}]", 0, 0, 3, 1);
mute    = checkbox("[8]Mute");

// exponential sweep: time runs from 0 to T and starts again
sweep = sin(2 * ma.PI * os.lf_sawpos(instFreq))
with {
    t = os.lf_sawpos(1 / sweepT) * sweepT;            // seconds into the sweep
    instFreq = sweepLo * (sweepHi / sweepLo) ^ (t / sweepT);
};

// a naive square: aliased on purpose, as a clipping and slew test
square = os.osc(freq) : ma.signum;

// every signal peaks near 0 dBFS before the level control (pink noise is
// quieter than white noise, so it is scaled up by 4)
generators = os.osc(freq), sweep, no.noise, no.pink_noise * 4, os.lf_imptrain(rate), square;

gain = ba.db2linear(levelDb) * (1 - mute) : si.smoo;

source = generators : ba.selectn(6, signal) : *(gain);

// channel routing: gains of the left and right outputs
channelGains(0) = 1, 1;
channelGains(1) = 1, 0;
channelGains(2) = 0, 1;
channelGains(3) = 1, -1;

process = source <: *(routeGain : (_, !)), *(routeGain : (!, _))
with {
    routeGain = par(k, 4, channelGains(k)) : ro.interleave(2, 4)
              : ba.selectn(4, routing), ba.selectn(4, routing);
};
