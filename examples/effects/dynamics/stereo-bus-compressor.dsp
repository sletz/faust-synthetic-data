// Stereo bus compressor
// A glue compressor for a mix bus or a group of tracks: both channels are
// measured by their RMS level, a stereo link sets how much the gain
// reduction of the two sides is shared (1 keeps the stereo image steady),
// and a dry/wet mix gives parallel ("New York") compression. The ratio
// control is converted into the "strength" of the library compressor
// (strength = 1 - 1/ratio), and a bargraph shows the deepest reduction.
//
// Signal flow: L, R -> RMS gain computer with knee and link (dB, per side)
//              -> meter, + makeup, dB to linear -> * L, R -> wet
//              output = dry * (1 - mix) + wet * mix
// Techniques: co.RMS_compression_gain_N_chan_db with N = 2, ro.interleave
// to pair each gain with its channel, min() of the two gains for the
// meter, attached to the gain path with attach(), si.smoo on makeup and mix.
// In this library function the release time is also the length of the
// sliding RMS window of the detector, so a long release averages longer.
// License: co.RMS_compression_gain_N_chan_db (Bart Brouns) is GPL-3.0-only,
// so this program is GPL-3.0-only too.

declare name "Stereo Bus Compressor";
declare description "Stereo-linked RMS bus compressor with soft knee, makeup, parallel mix and gain-reduction meter";
declare category "effects/dynamics";
declare tags "compressor, bus, glue, stereo, link, rms, parallel, meter";
declare author "faust-synthetic-data";
declare license "GPL-3.0-only";
declare version "1.0";

import("stdfaust.lib");

bus(x) = hgroup("Bus Compressor", x);

threshold = bus(vslider("[0]Threshold [unit:dB]", -20, -50, 0, 0.1));
ratio     = bus(vslider("[1]Ratio", 3, 1, 20, 0.01));
knee      = bus(vslider("[2]Knee [unit:dB]", 6, 0, 18, 0.1));
attack    = bus(vslider("[3]Attack [unit:ms] [scale:log]", 20, 0.1, 100, 0.01)) / 1000;
release   = bus(vslider("[4]Release [unit:ms] [scale:log]", 200, 20, 1200, 1)) / 1000;
link      = bus(vslider("[5]Stereo link", 1, 0, 1, 0.01));
makeup    = bus(vslider("[6]Makeup [unit:dB]", 4, 0, 24, 0.1)) : si.smoo;
mix       = bus(vslider("[7]Mix", 1, 0, 1, 0.01)) : si.smoo;
meter     = bus(vbargraph("[8]Gain reduction [unit:dB]", -20, 0));

strength = 1 - 1 / ratio;   // ratio 1 -> 0 (no compression), ratio 20 -> 0.95

// gain reduction of both channels in dB (prePost = 0: detector at the input)
gainsDb = co.RMS_compression_gain_N_chan_db(strength, threshold, attack, release, knee, 0, link, 2);

// show the deepest of the two reductions; attach keeps the meter computed
// while passing the gains on unchanged
showMeter(gl, gr) = attach(gl, min(gl, gr) : meter), gr;

toLinear = par(i, 2, +(makeup) : ba.db2linear);

// gains first, then the channels, then pair them: gL, L, gR, R
wet = si.bus(2) <: (gainsDb : showMeter : toLinear), si.bus(2)
    : ro.interleave(2, 2) : par(i, 2, *);

process = si.bus(2) <: wet, si.bus(2)
        : ro.interleave(2, 2) : par(i, 2, crossfade)
with {
    crossfade(w, d) = d * (1 - mix) + w * mix;
};
