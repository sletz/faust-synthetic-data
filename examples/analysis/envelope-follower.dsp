// Envelope follower (audio to control signal)
// Turns the loudness of the input into a slowly moving control signal
// between 0 and 1, ready to drive a filter cutoff, a VCA or a parameter of
// another program (sidechain, auto-wah, ducking, sonification). The level
// is measured as a peak or an RMS value, converted to dB, and mapped from a
// chosen dB window (Floor .. Ceiling) to 0 .. 1, so that the response
// follows how loud the sound seems rather than its raw amplitude. The
// output is the control signal itself (1 -> 1), also shown on a bargraph.
//
// Signal flow: input -> pre-gain -> peak (amp_follower_ar) or RMS
//              (rms_envelope_tau) -> dB -> map Floor..Ceiling to 0..1
//              -> optional inversion -> attack/release smoothing -> output
// Techniques: an.amp_follower_ar and an.rms_envelope_tau, select2 between
// them, ba.linear2db, a clamped linear map, si.onePoleSwitching for separate
// rise and fall times on the final control signal, attach + vbargraph.

declare name "Envelope Follower";
declare description "Peak or RMS envelope follower mapped in dB to a 0..1 control signal";
declare category "analysis";
declare tags "envelope follower, control signal, peak, rms, sidechain, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

detector = nentry("[0]Detector [style:menu{'Peak':0;'RMS':1}]", 0, 0, 1, 1);
preGain  = hslider("[1]Input gain [unit:dB]", 0, -24, 24, 0.1) : ba.db2linear : si.smoo;
floorDb  = hslider("[2]Floor [unit:dB]", -50, -90, -10, 0.1);
ceilDb   = hslider("[3]Ceiling [unit:dB]", -6, -40, 6, 0.1);
attack   = hslider("[4]Attack [unit:ms]", 10, 0.1, 500, 0.1) / 1000;
release  = hslider("[5]Release [unit:ms]", 150, 1, 3000, 1) / 1000;
invert   = checkbox("[6]Invert");

// fast detectors: the shaping of the motion is done at the end
peakLevel = an.amp_follower_ar(0.0005, 0.01);
rmsLevel  = an.rms_envelope_tau(0.01);

levelDb = _ <: peakLevel, rmsLevel : select2(detector) : max(1e-10) : ba.linear2db;

// Floor -> 0, Ceiling -> 1, clamped
mapDb(db) = (db - floorDb) / max(1, ceilDb - floorDb) : max(0) : min(1);

envelope = *(preGain) : levelDb : mapDb
        : (_ <: _, 1 - _ : select2(invert))
        : si.onePoleSwitching(attack, release);

process = envelope <: attach(_, vbargraph("[7]Envelope", 0, 1));
