// Sidechain ducker
// Turns a program signal down while a key signal is present: music that
// dips under a voice-over, a pad that pumps with the kick drum, a reverb
// return that makes room for the dry vocal. The program is the first
// input, the key (sidechain) the second; the output is the program only.
// The deeper the key goes above the threshold, the more the program is
// ducked, up to the depth; a hold time keeps the dip during short gaps of
// the key, then the program comes back with the release time.
//
// Inputs: 1 = program, 2 = key. Output: the ducked program (2 -> 1).
// Signal flow: key -> high-pass -> RMS envelope in dB -> amount above the
//              threshold, limited to the depth -> peak hold -> attack and
//              release -> dB to linear -> * program -> output
// Techniques: an.rms_envelope_tau as the key detector, the reduction
// computed in dB and handled as a positive magnitude so that ba.peakholder
// (hold) and si.onePoleSwitching (attack when it grows, release when it
// shrinks) apply to it directly, an attached vbargraph for the ducking.

declare name "Sidechain Ducker";
declare description "Ducks a program signal under a key signal with threshold, depth, hold, attack and release";
declare category "effects/dynamics";
declare tags "ducker, ducking, sidechain, key, voice-over, pumping, dynamics";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

duck(x) = hgroup("Ducker", x);

threshold = duck(vslider("[0]Threshold [unit:dB]", -30, -60, 0, 0.1));
depth     = duck(vslider("[1]Depth [unit:dB]", 12, 0, 40, 0.1));
amount    = duck(vslider("[2]Amount [unit:dB/dB] [tooltip:ducking per dB of key above threshold]", 1, 0.2, 4, 0.01));
attack    = duck(vslider("[3]Attack [unit:ms] [scale:log]", 10, 0.5, 200, 0.1)) / 1000;
holdTime  = duck(vslider("[4]Hold [unit:ms]", 80, 0, 1000, 1)) / 1000;
release   = duck(vslider("[5]Release [unit:ms] [scale:log]", 400, 20, 4000, 1)) / 1000;
keyHP     = duck(vslider("[6]Key high-pass [unit:Hz] [scale:log]", 60, 20, 2000, 1)) : si.smoo;
meter     = duck(vbargraph("[7]Ducking [unit:dB]", -40, 0));

// key level in dB
keyLevelDb = fi.highpass(2, keyHP) : an.rms_envelope_tau(0.01) : max(1e-9) : ba.linear2db;

// how many dB to duck (>= 0), held then smoothed
duckingDb = keyLevelDb
          : (_ - threshold) * amount : max(0) : min(depth)
          : ba.peakholder(int(holdTime * ma.SR))
          : si.onePoleSwitching(attack, release);

ducker(program, key) = program * ba.db2linear(0 - shown)
with {
    shown = key : duckingDb <: attach(_, 0 - _ : meter);
};

process = ducker;
