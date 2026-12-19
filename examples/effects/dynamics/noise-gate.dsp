// Noise gate with hysteresis and hold
// A gate that mutes (or turns down by the range) everything below a
// threshold, to remove hiss, hum or spill between notes. Three details
// make it behave like a good hardware gate: the detector listens through
// a high-pass filter so that low rumble does not open it; it opens at the
// threshold but only closes once the level has fallen a few dB lower
// (hysteresis), so it does not chatter on a level that hovers around the
// threshold; and a hold time keeps it open for a while after the level
// drops, before the release fades it out.
//
// Signal flow: input -> high-pass (sidechain) -> peak envelope in dB
//              -> open/closed state with hysteresis -> hold counter
//              -> target gain (1 or range) -> attack/release -> * input
// Techniques: the gate state is a one-bit recursion (~) that remembers if
// the gate was open; the hold is a counter closed with ~ that reloads
// while the gate is open and counts down otherwise; the peak envelope is
// max(|x|, decayed previous value); si.onePoleSwitching gives separate
// attack and release; an attached vbargraph shows the gain.

declare name "Noise Gate";
declare description "Noise gate with sidechain high-pass, hysteresis, hold time, attack, release and range";
declare category "effects/dynamics";
declare tags "gate, noise-gate, dynamics, hysteresis, hold, sidechain, expander";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate(x) = hgroup("Noise Gate", x);

threshold  = gate(vslider("[0]Threshold [unit:dB]", -40, -80, 0, 0.1));
hysteresis = gate(vslider("[1]Hysteresis [unit:dB]", 6, 0, 20, 0.1));
holdTime   = gate(vslider("[2]Hold [unit:ms]", 50, 0, 500, 1)) / 1000;
attack     = gate(vslider("[3]Attack [unit:ms] [scale:log]", 0.5, 0.05, 50, 0.01)) / 1000;
release    = gate(vslider("[4]Release [unit:ms] [scale:log]", 120, 5, 2000, 0.1)) / 1000;
range      = gate(vslider("[5]Range [unit:dB]", -60, -90, 0, 0.1));
scHighPass = gate(vslider("[6]Sidechain HP [unit:Hz] [scale:log]", 80, 20, 1000, 1)) : si.smoo;
meter      = gate(vbargraph("[7]Gain [unit:dB]", -90, 0));

// peak envelope: jumps to |x|, decays in 10 ms; then dB
envelopeDb = fi.highpass(2, scHighPass) : abs : peak : max(1e-9) : ba.linear2db
with {
    p = exp(-1 / (0.01 * ma.SR));
    peak = loop ~ _ with { loop(previous, x) = max(x, p * previous); };
};

// 1 when open: opens above the threshold, stays open until the level falls
// below threshold - hysteresis
gateState(level) = loop ~ _
with {
    loop(wasOpen) = (level > threshold) | (wasOpen & (level > threshold - hysteresis));
};

// stays 1 for holdTime after the state closes
holdOpen(isOpen) = counter ~ _ : >(0)
with {
    holdSamples = int(holdTime * ma.SR);
    counter(previous) = select2(isOpen, max(previous - 1, 0), holdSamples + 1);
};

gainCurve = envelopeDb : gateState : holdOpen
          : select2(_, ba.db2linear(range), 1)       // closed -> range, open -> 1
          : si.onePoleSwitching(attack, release);    // fast up, slow down

withMeter(g) = attach(g, ba.linear2db(g) : meter);

process = _ <: _, (gainCurve : withMeter) : *;
