// Pedalboard: gate, boost, drive and cabinet
// A small guitar pedalboard in the usual order, each pedal with its own
// bypass switch:
// 1. Noise gate, first so that it cuts the hum and hiss of the pickups
//    before the drive multiplies them.
// 2. Clean boost with a tilt EQ (more treble or more bass around 800 Hz) to
//    push the drive harder or to lift a solo.
// 3. Drive: a high-passed, anti-aliased arctangent saturation with a tone
//    filter.
// 4. Cabinet simulator, here a small open-back 1x12 speaker: less low end and
//    a softer top than a closed 4x12.
// Bypassing a pedal crossfades over a few milliseconds instead of clicking.
//
// Signal flow: input -> gate -> boost -> drive -> cabinet -> master
// Techniques: ef.gate_mono, fi.lowshelf/fi.highshelf as a tilt EQ,
// aa.arctan (antiderivative anti-aliasing), fi.peak_eq and fi.lowpass for the
// speaker, ba.bypass_fade for every pedal, hgroup per pedal.

declare name "Pedalboard";
declare description "Guitar pedalboard chain: noise gate, tilt boost, anti-aliased drive and 1x12 cabinet, with bypasses";
declare category "effects/amps-and-pedals";
declare tags "pedalboard, noise gate, boost, drive, cabinet, guitar, bypass, chain";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

fade = 1024; // bypass crossfade, in samples

// 1. Noise gate
gatePedal = ba.bypass_fade(fade, off, ef.gate_mono(thresh, 0.0005, hold, release))
with {
    g(x)    = hgroup("[0]Gate", x);
    off     = g(checkbox("[0]Bypass"));
    thresh  = g(hslider("[1]Threshold [unit:dB]", -50, -90, -10, 0.1));
    hold    = g(hslider("[2]Hold [unit:ms]", 50, 0, 500, 1)) / 1000;
    release = g(hslider("[3]Release [unit:ms]", 80, 5, 500, 1)) / 1000;
};

// 2. Boost with tilt EQ: +t dB of treble and -t dB of bass, or the reverse
boostPedal = ba.bypass_fade(fade, off, boost)
with {
    g(x)  = hgroup("[1]Boost", x);
    off   = g(checkbox("[0]Bypass"));
    gain  = g(hslider("[1]Gain [unit:dB]", 6, 0, 20, 0.1)) : ba.db2linear : si.smoo;
    tilt  = g(hslider("[2]Tilt [unit:dB]", 2, -6, 6, 0.1)) : si.smoo;
    boost = *(gain) : fi.lowshelf(1, 0 - tilt, 800) : fi.highshelf(1, tilt, 800);
};

// 3. Drive
drivePedal = ba.bypass_fade(fade, off, drive)
with {
    g(x)   = hgroup("[2]Drive", x);
    off    = g(checkbox("[0]Bypass"));
    amount = g(hslider("[1]Drive [unit:dB]", 20, 0, 40, 0.1)) : ba.db2linear : si.smoo;
    tone   = g(hslider("[2]Tone [unit:Hz] [scale:log]", 3000, 800, 8000, 1)) : si.smoo;
    vol    = g(hslider("[3]Volume [unit:dB]", -6, -30, 6, 0.1)) : ba.db2linear : si.smoo;
    // aa.arctan saturates at pi/2: divide to bring it back to +-1
    drive  = fi.highpass(1, 300) : *(amount) : aa.arctan : *(2 / ma.PI)
           : fi.lowpass(2, tone) : *(vol);
};

// 4. Cabinet: open-back 1x12
cabPedal = ba.bypass_fade(fade, off, speaker)
with {
    off     = hgroup("[3]Cabinet", checkbox("[0]Bypass"));
    speaker = fi.highpass(2, 100)
            : fi.peak_eq(3, 140, 80)      // cone resonance
            : fi.peak_eq(-3, 800, 600)    // slight mid dip
            : fi.peak_eq(4, 2200, 1200)   // presence of a 12-inch cone
            : fi.lowpass(4, 6000);
};

master = hslider("[4]Master [unit:dB]", -6, -40, 6, 0.1) : ba.db2linear : si.smoo;

process = gatePedal : boostPedal : drivePedal : cabPedal : *(master);
