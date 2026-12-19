// Mono channel strip
// The dynamics section of a mixing-console channel, in its usual order: a
// low cut that removes DC and rumble, a noise gate that silences the
// channel between phrases, a compressor with makeup gain that evens out the
// level, and a peak limiter that catches what is left. Each stage has its
// own bypass switch, so that its effect can be heard by comparison; a
// bypassed stage is fed with silence, so it starts again from a clean state
// when it is switched back in.
//
// Signal flow: input -> low cut (fi.dcblockerat) -> gate (ef.gate_mono)
//              -> compressor (co.compressor_mono) -> makeup
//              -> limiter (co.limiter_1176_R4_mono) -> output level -> output
// Techniques: fi.dcblockerat as a first-order low cut with an adjustable
// break frequency, ef.gate_mono with hold, co.compressor_mono with times in
// seconds converted from ms, the fixed 1176-style limiter of the library
// (4:1 above -6 dB, 0.8 ms attack, 0.5 s release), ba.bypass1 around each
// stage, group paths in the labels (h:.../v:...) for one panel per stage.

declare name "Channel Strip";
declare description "Mono channel strip: low cut, gate, compressor and limiter, each stage with its own bypass";
declare category "effects/dynamics";
declare tags "channel strip, gate, compressor, limiter, low cut, bypass, console";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// --- low cut: DC blocker with an adjustable break frequency (-3 dB point)
lcOff  = checkbox("h:Channel Strip/v:[0]Low cut/[0]Bypass");
lcFreq = vslider("h:Channel Strip/v:[0]Low cut/[1]Frequency [unit:Hz] [scale:log]", 40, 5, 300, 1) : si.smoo : max(5);
lowCut = fi.dcblockerat(lcFreq);

// --- gate
gtOff    = checkbox("h:Channel Strip/v:[1]Gate/[0]Bypass");
gtThresh = vslider("h:Channel Strip/v:[1]Gate/[1]Threshold [unit:dB]", -50, -90, -10, 0.1);
gtHold   = vslider("h:Channel Strip/v:[1]Gate/[2]Hold [unit:ms]", 80, 0, 500, 1) / 1000;
gtRel    = vslider("h:Channel Strip/v:[1]Gate/[3]Release [unit:ms] [scale:log]", 60, 5, 1000, 1) / 1000;
gate     = ef.gate_mono(gtThresh, 0.0005, gtHold, gtRel);

// --- compressor, followed by its makeup gain
cpOff    = checkbox("h:Channel Strip/v:[2]Compressor/[0]Bypass");
cpThresh = vslider("h:Channel Strip/v:[2]Compressor/[1]Threshold [unit:dB]", -20, -50, 0, 0.1);
cpRatio  = vslider("h:Channel Strip/v:[2]Compressor/[2]Ratio", 3, 1, 20, 0.1);
cpAtt    = vslider("h:Channel Strip/v:[2]Compressor/[3]Attack [unit:ms] [scale:log]", 8, 0.1, 100, 0.1) / 1000;
cpRel    = vslider("h:Channel Strip/v:[2]Compressor/[4]Release [unit:ms] [scale:log]", 150, 10, 2000, 1) / 1000;
cpMakeup = vslider("h:Channel Strip/v:[2]Compressor/[5]Makeup [unit:dB]", 4, 0, 24, 0.1) : ba.db2linear : si.smoo;
compressor = co.compressor_mono(cpRatio, cpThresh, cpAtt, cpRel) : *(cpMakeup);

// --- limiter: fixed settings, only a bypass
lmOff   = checkbox("h:Channel Strip/v:[3]Limiter/[0]Bypass");
limiter = co.limiter_1176_R4_mono;

output = vslider("h:Channel Strip/v:[4]Output/[0]Level [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

process = ba.bypass1(lcOff, lowCut)
        : ba.bypass1(gtOff, gate)
        : ba.bypass1(cpOff, compressor)
        : ba.bypass1(lmOff, limiter)
        : *(output);
