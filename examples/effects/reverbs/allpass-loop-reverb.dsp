// Allpass loop reverb
// A reverb built from one closed loop rather than a bank of parallel combs.
// The input is first smeared in time by four Schroeder allpass diffusers
// (fixed, integer delays). It then enters a loop of two stages; each stage
// is a modulated allpass, a long fixed delay and a one-pole damping filter.
// The signal goes round and round the loop, losing a little level and
// treble on each trip; the modulated allpasses keep shifting the echo
// pattern so that the tail does not ring. The left output is read after
// the first stage and the right output after the second, which gives two
// different but related tails. The loop gain comes from the wanted decay
// time: a trip of length L seconds is scaled by 10^(-3 L / T60). The
// damping filter takes more on top of that, so the measured broadband tail
// is shorter than the setting (about 1.8 s for 2.5 s with the defaults).
//
// Signal flow: (L + R) / 2 -> 4 x allpass_comb -> (+ loop) -> stage A -> L
//              stage A -> stage B -> R, and back to the loop input
//              stage = allpass_fcomb (LFO) -> @ delay -> one-pole LP -> * g
// Techniques: fi.allpass_comb for the diffusers, fi.allpass_fcomb with an
// LFO-modulated fractional delay inside the loop (linear interpolation, so
// not exactly allpass: it adds a slight damping), the @ primitive for the
// constant loop delays from ba.sec2samp, a three-output recursion that
// returns its feedback signal and two taps, a decay gain from a T60.
// Idea from: the "allpass loop" reverbs described by W. Gardner (1998) and
// J. Dattorro (1997); written for this corpus.

declare name "Allpass Loop Reverb";
declare description "Stereo reverb from four allpass diffusers and a two-stage modulated allpass loop with T60 decay control";
declare category "effects/reverbs";
declare tags "reverb, allpass, loop, diffusion, modulation, schroeder, t60";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

t60       = hslider("[0]Decay [unit:s] [tooltip:Time for the tail to fall by 60 dB]", 2.5, 0.3, 12, 0.01) : si.smoo : max(0.3);
diffusion = hslider("[1]Diffusion", 0.7, 0, 0.85, 0.01) : si.smoo;
damping   = hslider("[2]Damping [unit:Hz] [scale:log]", 5000, 800, 16000, 1);
modDepth  = hslider("[3]Mod Depth [unit:ms]", 0.4, 0, 1.5, 0.01) : si.smoo;
modRate   = hslider("[4]Mod Rate [unit:Hz]", 0.7, 0.05, 3, 0.01);
mix       = hslider("[5]Mix", 0.3, 0, 1, 0.01) : si.smoo;

// input diffusers: whole-sample delays, at most 13 ms (2500 samples at 192 kHz)
diffuser(t) = fi.allpass_comb(4096, ba.sec2samp(t) : int, diffusion);
diffusers = diffuser(0.0047) : diffuser(0.0036) : diffuser(0.0127) : diffuser(0.0093);

// one stage of the loop: modulated allpass, fixed delay, damping, decay gain
stage(apTime, delayTime, phase) =
      fi.allpass_fcomb(MAXAP, apLength, -0.6)
    : @(ba.sec2samp(delayTime) : int)
    : fi.lowpass(1, damping)
    : *(gain)
with {
    MAXAP = 2 ^ 14; // 45 ms of allpass at 192 kHz, plus the modulation
    // a whole number of samples plus the LFO: with no modulation the
    // interpolation is exact and the allpass loses nothing
    apLength = int(ba.sec2samp(apTime)) + ba.sec2samp(modDepth / 1000) * (1 + os.oscp(modRate, phase)) / 2;
    // each stage loses 60 dB in T60 seconds, in proportion to its length
    gain = pow(10, -3 * (apTime + delayTime) / t60);
};

stageA = stage(0.0226, 0.1490, 0);
stageB = stage(0.0305, 0.1250, ma.PI / 2);

// the loop: outputs the feedback signal, then the two taps
loopBody(fromB, x) = b, a, b
with {
    a = x + fromB : stageA;
    b = a : stageB;
};
tank = loopBody ~ _ : !, _, _;

// the tail energy grows as 1 / (1 - g^2) for a loop gain g: compensate
loopGain = pow(10, -3 * (0.0226 + 0.1490 + 0.0305 + 0.1250) / t60);
outGain = 0.7 * sqrt(1 - loopGain * loopGain);

process(l, r) = (l + r) / 2 : diffusers : tank : *(outGain), *(outGain)
              : wetDry
with {
    wetDry(wl, wr) = l * (1 - mix) + wl * mix, r * (1 - mix) + wr * mix;
};
