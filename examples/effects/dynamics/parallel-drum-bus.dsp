// Parallel drum bus
// A stereo processor for a drum group: a linked noise gate cuts the bleed
// and the ring between hits, a hard-working compressor squashes a copy of
// the drums, and that copy is blended under the untouched signal ("New
// York" or parallel compression), which thickens the sustain and the room
// while the dry path keeps the attack of every hit. A limiter on the sum
// catches the peaks. Both channels share one gain in the gate, the
// compressor and the limiter, so the stereo image does not lean when one
// side is louder.
//
// Signal flow: L,R -> ef.gate_stereo -> split
//              dry, (co.compressor_stereo -> makeup) -> blend
//              -> co.limiter_1176_R4_stereo (switchable) -> output level -> L,R
// Techniques: ef.gate_stereo with hold, co.compressor_stereo (gain computed
// from the sum of both channels' levels), a dry/compressed crossfade on two
// channel pairs with si.bus and ro.interleave, ba.bypass2 to switch the
// gate and the limiter in and out.

declare name "Parallel Drum Bus";
declare description "Stereo drum bus: linked gate, parallel (New York) compression and a 1176-style limiter";
declare category "effects/dynamics";
declare tags "drum bus, parallel compression, new york compression, gate, limiter, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gateOff  = checkbox("h:Drum Bus/v:[0]Gate/[0]Bypass");
gThresh  = vslider("h:Drum Bus/v:[0]Gate/[1]Threshold [unit:dB]", -40, -80, -10, 0.1);
gHold    = vslider("h:Drum Bus/v:[0]Gate/[2]Hold [unit:ms]", 50, 0, 300, 1) / 1000;
gRelease = vslider("h:Drum Bus/v:[0]Gate/[3]Release [unit:ms] [scale:log]", 80, 5, 1000, 1) / 1000;

cThresh  = vslider("h:Drum Bus/v:[1]Squash/[0]Threshold [unit:dB]", -30, -60, 0, 0.1);
cRatio   = vslider("h:Drum Bus/v:[1]Squash/[1]Ratio", 8, 1, 20, 0.1);
cAttack  = vslider("h:Drum Bus/v:[1]Squash/[2]Attack [unit:ms] [scale:log]", 3, 0.1, 50, 0.1) / 1000;
cRelease = vslider("h:Drum Bus/v:[1]Squash/[3]Release [unit:ms] [scale:log]", 120, 20, 1000, 1) / 1000;
cMakeup  = vslider("h:Drum Bus/v:[1]Squash/[4]Makeup [unit:dB]", 12, 0, 30, 0.1) : ba.db2linear : si.smoo;
blend    = vslider("h:Drum Bus/v:[1]Squash/[5]Blend [tooltip:0 dry only, 1 compressed only]", 0.4, 0, 1, 0.01) : si.smoo;

limOff   = checkbox("h:Drum Bus/v:[2]Output/[0]Limiter bypass");
level    = vslider("h:Drum Bus/v:[2]Output/[1]Level [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

gate   = ef.gate_stereo(gThresh, 0.0002, gHold, gRelease);
squash = co.compressor_stereo(cRatio, cThresh, cAttack, cRelease) : par(c, 2, *(cMakeup));

// (dryL, dryR, wetL, wetR) -> (L, R): crossfade per channel
mix2 = ro.interleave(2, 2) : par(c, 2, crossfade)
with {
    crossfade(dry, wet) = dry * (1 - blend) + wet * blend;
};

parallel = si.bus(2) <: si.bus(2), squash : mix2;

process = ba.bypass2(gateOff, gate)
        : parallel
        : ba.bypass2(limOff, co.limiter_1176_R4_stereo)
        : par(c, 2, *(level));
