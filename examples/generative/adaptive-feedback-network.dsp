// Adaptive feedback network
// A small self-regulating audio ecosystem, in the spirit of the feedback
// works of Agostino Di Scipio and Dario Sanfilippo (a generic design, not a
// reconstruction of any of their pieces). Four nodes, each a delay line and
// a band-pass filter, feed one another through an orthogonal matrix. Every
// node listens to itself: its RMS level sets its own gain (too loud, it
// turns itself down; too quiet, it turns itself up) and shifts its filter
// frequency, so the network never settles and never explodes. An external
// input (a microphone in the room) enters every node, and a faint internal
// noise lets the network wake up on its own in silence.
//
// Signal flow: (input + noise floor) + Hadamard(feedback) * coupling
//              -> 4 nodes: delay -> band-pass (center follows the level)
//              -> gain = target / RMS -> tanh -> feedback and output
//              left = nodes 1 + 3, right = nodes 2 + 4
// Techniques: ~ over a bus of 4 signals, ro.hadamard as feedback matrix,
// de.delay, fi.svf.bp normalized by 1/Q, an.rms_envelope_tau as the level
// detector, a gain law clamped between bounds, ma.tanh in the loop to keep
// every node bounded whatever the controls.

declare name "Adaptive Feedback Network";
declare description "Self-regulating network of four delay and band-pass nodes whose gains and filters follow their own RMS levels";
declare category "generative";
declare tags "feedback, adaptive, self-regulating, ecosystemic, network, rms, delay, generative";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

target   = hslider("[0]Target Level [unit:dB]", -20, -50, -10, 0.1) : ba.db2linear;
coupling = hslider("[1]Coupling", 0.7, 0, 1, 0.01) : si.smoo;
inGain   = hslider("[2]Input Gain", 0.5, 0, 1, 0.01) : si.smoo;
adapt    = hslider("[3]Adaptation Time [unit:s]", 1.5, 0.1, 10, 0.01);
drift    = hslider("[4]Filter Drift", 0.5, 0, 1, 0.01);
size     = hslider("[5]Size", 1, 0.25, 3, 0.01);
level    = hslider("[6]Level", 0.9, 0, 1, 0.01) : si.smoo;

N = 4;
delaysMs = (37, 53, 71, 97);
centers  = (180, 450, 1100, 2700);   // Hz, before the adaptive shift
Q = 4;
maxDelay = 65536;

// one node: delay, adaptive band-pass, self-regulated gain
node(i) = de.delay(maxDelay, d) : bandpass : regulate
with {
    d = int(ba.take(i + 1, delaysMs) * size * ma.SR / 1000) : max(1);
    bandpass(x) = x : fi.svf.bp(fc, Q) : /(Q)
    with {
        // louder than the target: the filter moves up (up to one octave)
        ratio = an.rms_envelope_tau(adapt, x) / target : max(0.25) : min(4);
        fc = ba.take(i + 1, centers) * pow(2, drift * 0.5 * log(ratio) / log(2));
    };
    regulate(x) = ma.tanh(x * gain)
    with {
        gain = target / max(an.rms_envelope_tau(adapt, x), 1e-4) : min(20);
    };
};

// incoming signal of every node: external input + faint noise, plus feedback
inject = _ <: par(i, N, *(inGain) + 0.0005 * no.noises(N, i));
mixing = ro.hadamard(N) : par(i, N, *(coupling / 2));   // H4 / 2 is orthogonal

network = (mixing, inject : ro.interleave(N, 2) : par(i, N, + : node(i))) ~ si.bus(N);

// each output is the sum of two nodes bounded by tanh: at most `level`
process = network : ro.interleave(2, 2) : (+, +) : par(c, 2, *(0.5 * level));
