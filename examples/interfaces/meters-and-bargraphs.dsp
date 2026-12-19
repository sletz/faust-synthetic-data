// Stereo meter bridge (bargraphs and LEDs)
// A stereo pass-through with a trim, showing what Faust bargraphs can
// display: per channel a peak meter with a falling peak-hold line, an RMS
// meter, a numerical readout of the held peak and a clip LED; for the pair
// a correlation (phase) meter. A bargraph is an output widget: the program
// writes a value, the interface reads it (once per audio buffer in most
// architectures, so it shows the last value of the buffer: the meters below
// hold their maxima long enough to be seen).
//   vbargraph / hbargraph   vertical or horizontal bar, with a range;
//   [style:led]             a lamp whose intensity follows the value;
//   [style:numerical]       a number instead of a bar;
//   [unit:dB]               the unit printed next to the value.
// `attach(x, y)` returns x and keeps y alive: the meters hang on the signal
// without changing it.
//
// Signal flow: L, R -> trim -> output, and from the output:
//              peak (instant attack, 1.5 s hold then 20 dB/s fall),
//              RMS (300 ms), clip LED (held 1 s), correlation
// Techniques: peak hold written with ~ and a hold counter, an.rms_envelope_tau,
// ba.linear2db, a one-pole average for the correlation, attach, par over
// the two channels with %i labels in vgroups.

declare name "Meters and Bargraphs";
declare description "Stereo meter bridge: peak with hold, RMS, numeric peak, clip LED and correlation meter";
declare category "interfaces";
declare tags "meter, bargraph, peak, rms, led, correlation, vu, attach";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

trim = hslider("[0]Trim [unit:dB]", 0, -24, 12, 0.1) : ba.db2linear : si.smoo;

// peak with hold: jumps up at once, stays holdTime seconds, then falls at
// 20 dB per second (a constant factor per sample, so the fall is linear in
// dB). The state is linear, starting from silence.
peakHoldDb(x) = abs(x) : loop ~ (_, _) : (_, !) : max(1e-6) : ba.linear2db
with {
    holdSamples = 1.5 * ma.SR;
    fall = ba.db2linear(-20 / ma.SR);         // gain per sample
    loop(level, count, in) = next, nextCount
    with {
        rising    = in >= level;
        next      = select2(rising, select2(count > 0, max(in, level * fall), level), in);
        nextCount = select2(rising, max(0, count - 1), holdSamples);
    };
};

rmsDb(x) = x : an.rms_envelope_tau(0.3) : max(1e-6) : ba.linear2db;

// clip lamp: on for one second after a sample at or above 0 dBFS
clipLed(x) = (abs(x) >= 0.999) : ba.peakholder(int(ma.SR));

channel(i) = vgroup("[1]Channel %i", meter)
with {
    meter(x) = x : attach(_, peakHoldDb(x) : vbargraph("[0]Peak [unit:dB]", -60, 6))
                 : attach(_, rmsDb(x) : vbargraph("[1]RMS [unit:dB]", -60, 6))
                 : attach(_, peakHoldDb(x) : hbargraph("[2]Held peak [style:numerical] [unit:dB]", -60, 6))
                 : attach(_, clipLed(x) : vbargraph("[3]Clip [style:led]", 0, 1));
};

correlation(l, r) = avg(l * r) / sqrt(max(1e-12, avg(l * l) * avg(r * r)))
with { avg = si.smooth(ba.tau2pole(0.3)); };

phaseMeter(l, r) = l, r <: _, _, (correlation : hbargraph("[2]Correlation", -1, 1)) : _, attach;

process = par(i, 2, *(trim)) : hgroup("Meters", (channel(0), channel(1)) : phaseMeter);
