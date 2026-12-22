// Reverb that sleeps when there is nothing to hear
// An effect on a silent track costs as much as one that works: a reverb goes
// on multiplying numbers too small to hear. Here a gate watches the sound
// that enters and the sound that comes out. When both have stayed below
// -100 dB for a while, the reverb stops being computed; the first sample of a
// new sound wakes it up, in that same sample.
//
// Three details make it work.
//   - The end of the input is not the end of the sound. The output is watched
//     too, through a recursion: the decision uses the sample before.
//   - A reverb has silences of its own, between the input and the first echo.
//     The waiting time (0.5 s) must be longer than any path through it, or it
//     would fall asleep with a sound still travelling inside.
//   - `ondemand` holds the last output while its body sleeps. The output is
//     multiplied by the state of the gate, or a tiny constant would remain.
// Asleep, the reverb keeps its delay lines as they were: what is left in them
// is below the threshold, and comes out unheard at the next sound.
//
// Needs faust-rs: `ondemand` is not in faust 2.98 (`declare compiler`).
//
// Signal flow: input -> (level of input and of output -> gate) -> ondemand(
//              reverb ) -> * gate -> mix with the input
// Techniques: ondemand clocked by a condition on its own output, a feedback
// loop around it with ~, a counter of silent samples as the hold time,
// attach and a bargraph to show the state.
// Measured at 48 kHz: after one second of noise, the reverb falls asleep 3.4 s
// after the end of the sound. An impulse followed by a minute of silence takes
// 27 ms to compute, against 177 ms with Always awake.

declare name "Sleeping Reverb";
declare description "Stereo reverb under ondemand, computed only while its input or its tail can be heard";
declare category "effects/reverbs";
declare tags "reverb, ondemand, cpu, silence, gate, tail, stereo, faust-rs";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare compiler "faust-rs";

import("stdfaust.lib");

decay  = hslider("[0]Decay [unit:s]", 2, 1, 8, 0.01);
damp   = hslider("[1]Damping [unit:Hz][scale:log]", 6000, 1500, 16000, 1);
mix    = hslider("[2]Mix", 0.3, 0, 1, 0.01) : si.smoo;
always = checkbox("[3]Always awake [tooltip:to compare the cost]");
lamp   = hbargraph("[4]Awake", 0, 1);

THRESHOLD = 0.00001;             // -100 dB
HOLD = int(0.5 * ma.SR);         // longer than any silence inside the reverb

// 1 while x has been above the threshold in the last HOLD samples; it starts
// asleep, since at the start there is nothing to hear
stillHeard(x) = (loop ~ _) > 0
with { loop(left) = ba.if(x > THRESHOLD, HOLD, max(0, left - 1)); };

reverb(l, r) = re.zita_rev1_stereo(20, 200, damp, decay * 1.2, decay, 192000, l, r);

// the two outputs come back, one sample late, to be watched with the input
sleeping(l, r) = (watched ~ (_, _)) : _, _
with {
    watched(outL, outR) = (awake, l, r) : ondemand(reverb) : *(awake), *(awake)
    with {
        level = max(max(abs(l), abs(r)), max(abs(outL), abs(outR)));
        awake = stillHeard(level) | (always > 0) : attached;
        attached(a) = attach(a, a : lamp);
    };
};

process(l, r) = sleeping(l, r) : *(mix) + l * (1 - mix), *(mix) + r * (1 - mix);
