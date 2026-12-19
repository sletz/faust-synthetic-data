// Reverb algorithm selector
// Three stereo reverbs of the Faust libraries behind one set of controls,
// to compare them on the same material. re.jpverb is a lush, chorused hall
// with a three-band decay time; re.greyhole is a diffuser in a feedback loop
// with a long modulated delay, which turns sounds into washes and echoes;
// re.dattorro_rev is the plate of Dattorro (1997), without modulation. The
// common controls are translated for each one: the decay time is the T60
// of jpverb, sets the loop feedback of greyhole from its loop delay, and
// sets the decay coefficient of the Dattorro tank from the length of its
// loop. Size and modulation have no effect on the Dattorro plate, whose
// delay lengths are fixed numbers of samples. The three run all the time
// and the selector crossfades between their outputs, so switching is
// silent but the CPU cost is that of the three. Measured on an impulse
// with the default 3 s, the broadband tail lasts about 4.2 s with jpverb
// (its low band decays longest), 3.6 s with greyhole and 2.7 s with the
// plate: the translations are approximate, as the reverbs are. faust 2.98
// warns that jpverb and greyhole, whose LFOs are rotation oscillators
// (os.oscrs, os.oscrc), are certified for 30 s in single precision; the
// warning goes away with -double.
//
// Signal flow: L, R -> jpverb  ---+
//              L, R -> greyhole ---+-> crossfade by algorithm -> dry/wet
//              L, R -> dattorro ---+
// Techniques: re.jpverb, re.greyhole, re.dattorro_rev (pre-delay given as a
// constant number of samples with ba.sec2samp), mapping one T60 to three
// different decay parameters, per-algorithm level trims measured with white
// noise, smoothed selection weights instead of a hard select.

declare name "Reverb Algorithm Selector";
declare description "Switch between re.jpverb, re.greyhole and re.dattorro_rev with shared decay, damping, size and modulation controls";
declare category "effects/reverbs";
declare tags "reverb, jpverb, greyhole, dattorro, plate, selector, comparison, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

algo     = nentry("[0]Algorithm [style:menu{'JPverb':0;'Greyhole':1;'Dattorro plate':2}]", 0, 0, 2, 1);
decay    = hslider("[1]Decay [unit:s]", 3, 0.5, 10, 0.01) : si.smoo : max(0.5);
damping  = hslider("[2]Damping", 0.3, 0, 0.9, 0.01) : si.smoo;
size     = hslider("[3]Size", 1, 0.5, 3, 0.01) : si.smoo : max(0.5);
modDepth = hslider("[4]Mod Depth", 0.2, 0, 1, 0.01) : si.smoo;
modRate  = hslider("[5]Mod Rate [unit:Hz]", 0.5, 0.05, 5, 0.01) : si.smoo;
mix      = hslider("[6]Mix", 0.35, 0, 1, 0.01) : si.smoo;

// JPverb: decay is its T60; low/mid/high multipliers keep the lows longer
jp = re.jpverb(decay, damping, size, 0.707, modDepth, modRate,
               1.0, 0.9, 0.6, 500, 3500);

// Greyhole: a loop delay that follows the size; a trip of dt seconds with a
// gain fb falls by 60 dB in T60 when fb = 10^(-3 dt / T60)
grey = re.greyhole(dt, damping, size, 0.7, fb, modDepth, modRate)
with {
    dt = 0.15 * size;
    fb = pow(10, -3 * dt / decay) : min(0.95);
};

// Dattorro plate: its tank goes through 19162 samples of delay per figure
// eight and applies the decay coefficient four times; the lengths are in
// samples, so the coefficient depends on the sampling rate. (faust 2.98's
// dattorro_rev reads its last tank delays at 1800 and 2656 samples, the
// allpass lengths, where the paper has 3720 and 3163: 19162 counts what it
// does.)
plate = re.dattorro_rev(preDelay, bandwidth, 0.75, 0.625, coef, 0.7, 0.5, damping * 0.8)
with {
    preDelay  = ba.sec2samp(0.012) : int; // a constant: dattorro_rev needs one
    bandwidth = 1 - 0.5 * damping;
    coef      = pow(10, -3 * 19162 / (4 * decay * ma.SR)) : min(0.95);
};

// level trims, measured with white noise at the default settings
weight(k) = (int(algo) == k) : si.smoo;
selected = si.bus(2) <: jp, grey, plate : trim(0, 0.5), trim(1, 0.42), trim(2, 0.5)
         :> _, _
with {
    trim(k, g) = *(g * weight(k)), *(g * weight(k));
};

process(l, r) = (l, r) : selected : wetDry
with {
    wetDry(wl, wr) = l * (1 - mix) + wl * mix, r * (1 - mix) + wr * mix;
};
