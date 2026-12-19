// Ducking delay
// A stereo echo that steps aside while you play: an envelope follower listens
// to the dry input, and while it is above a threshold the echoes are turned
// down. When the playing stops the echoes swell back up and fill the gap.
// This keeps a long, dense delay from blurring fast phrases, a classic trick
// of vocal and guitar delays.
//
// Signal flow: L, R -> stereo delay with feedback -> * duck gain -> + dry
//              duck gain: max(|L|, |R|) -> envelope follower -> dB
//              -> amount above threshold -> attenuation (limited to a depth)
// Techniques: an.amp_follower_ar (fast attack, slow release) as side chain,
// ba.linear2db and ba.db2linear for a gain computer in decibels, de.fdelay in
// two independent feedback loops (the right one slightly longer for width),
// si.smooth on the gain, attach to show the reduction on a bargraph.

declare name "Ducking Delay";
declare description "Stereo delay whose echoes are turned down while the input is loud and swell back in the gaps";
declare category "effects/delays";
declare tags "delay, echo, ducking, sidechain, envelope follower, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

time      = hslider("h:[0]Delay/[0]Time [unit:ms]", 450, 20, 1500, 1) : si.smoo;
offset    = hslider("h:[0]Delay/[1]Right Offset [unit:ms]", 20, 0, 100, 1) : si.smoo;
feedback  = hslider("h:[0]Delay/[2]Feedback", 0.5, 0, 0.95, 0.01);
tone      = hslider("h:[0]Delay/[3]Tone [unit:Hz] [scale:log]", 6000, 500, 16000, 1);
mix       = hslider("h:[0]Delay/[4]Mix", 0.5, 0, 1, 0.01) : si.smoo;
threshold = hslider("h:[1]Ducking/[0]Threshold [unit:dB]", -30, -60, 0, 0.1);
depth     = hslider("h:[1]Ducking/[1]Depth [unit:dB]", 18, 0, 40, 0.1);
release   = hslider("h:[1]Ducking/[2]Release [unit:ms]", 300, 20, 2000, 1) / 1000;
duckMeter = vbargraph("h:[1]Ducking/[3]Reduction [unit:dB]", -40, 0);

MAXDELAY = 2 ^ 18; // samples: 1.6 s at 96 kHz

// one echo channel: a delay with a filtered feedback loop
echo(ms) = (+ : de.fdelay(MAXDELAY, ms * ma.SR / 1000)) ~ (fi.lowpass(1, tone) : *(feedback));

// the gain applied to the echoes, computed from the dry input level
duckGain(l, r) = max(abs(l), abs(r))
    : an.amp_follower_ar(0.005, release)
    : ba.linear2db
    : aboveThreshold
    : ba.db2linear
    : si.smooth(ba.tau2pole(0.01))
    <: attach(_, ba.linear2db : duckMeter)
with {
    // attenuation grows with the level above the threshold, up to `depth`
    aboveThreshold(levelDb) = 0 - min(depth, max(0, levelDb - threshold));
};

process(l, r) = l + mix * g * echoL, r + mix * g * echoR : *(0.7), *(0.7)
with {
    g = duckGain(l, r);
    echoL = l : echo(time);
    echoR = r : echo(time + offset);
};
