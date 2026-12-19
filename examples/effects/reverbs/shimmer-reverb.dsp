// Shimmer reverb
// A large reverb whose tail rises in pitch: part of the reverb output is
// transposed up (an octave by default) and fed back into the reverb input.
// Each trip around the loop adds a higher layer, so a held chord blooms into
// a bright, organ-like halo above the notes. A high-pass keeps the low end
// out of the loop and a soft limiter keeps the loop bounded.
//
// Signal flow: L, R -> (+ shimmer feedback) -> zita_rev1 stereo FDN reverb
//              -> output; reverb -> transpose (+12 st) -> high-pass
//              -> soft limit -> * shimmer -> back into the reverb input
// Techniques: built on the libraries: re.zita_rev1_stereo (an 8-line FDN
// with two-band decay), ef.transpose (two crossfaded delay-line readers) in
// a two-channel ~ loop, fi.highpass, ma.tanh as a safety limiter, and the :>
// merge to add the feedback to the inputs.

declare name "Shimmer Reverb";
declare description "Large stereo reverb with a pitch-shifted feedback loop that makes the tail rise in octaves";
declare category "effects/reverbs";
declare tags "reverb, shimmer, pitch shift, feedback, ambient, fdn, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// si.smoo starts from 0: the max() keeps the smoothed values in the slider
// ranges, since zita_rev1 divides by sqrt(T60) and a 0 would poison the loop
t60     = hslider("h:[0]Reverb/[0]Decay [unit:s]", 4, 1, 12, 0.1) : si.smoo : max(1);
lowT60  = hslider("h:[0]Reverb/[1]Low Decay [unit:s]", 3, 1, 12, 0.1) : si.smoo : max(1);
damp    = hslider("h:[0]Reverb/[2]High Damping [unit:Hz] [scale:log]", 6000, 1500, 20000, 1) : si.smoo : max(1500);
shimmer = hslider("h:[1]Shimmer/[0]Amount", 0.5, 0, 1, 0.01) : si.smoo;
shift   = hslider("h:[1]Shimmer/[1]Shift [unit:st]", 12, -12, 24, 1);
mix     = hslider("h:[2]Output/[0]Mix", 0.35, 0, 1, 0.01) : si.smoo;

// the reverb: pre-delay 30 ms, crossover at 200 Hz, a damping frequency
reverb = re.zita_rev1_stereo(30, 200, damp, lowT60, t60, 192000);

// what goes back: pitch-shifted, without lows, bounded, scaled; zita_rev1
// lowers its output as 1 / sqrt(T60), the sqrt(t60) factor undoes that so
// that the amount of shimmer does not depend on the decay
WINDOW = 4096; // samples: longer windows smear less but delay more
XFADE  = 1024;
shimmerPath = ef.transpose(WINDOW, XFADE, shift)
            : fi.highpass(2, 300)
            : ma.tanh
            : *(shimmer * sqrt(t60));

// the loop: the 2 feedback signals are merged (:>) with the 2 inputs
loop = (si.bus(4) :> reverb) ~ (shimmerPath, shimmerPath);

process(l, r) = l, r : loop : *(mix) + l * (1 - mix), *(mix) + r * (1 - mix);
