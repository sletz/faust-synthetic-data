// Brickwall lookahead limiter
// A stereo limiter that never lets a sample pass above the ceiling. The
// audio is delayed by a short lookahead, so the gain can start going down
// before a peak arrives: the reduction is spread over the lookahead time
// instead of being applied instantly, which would distort. The two channels
// share one gain so that the stereo image does not move.
//
// Signal flow: max(|L|, |R|) -> gain needed (ceiling / peak, at most 1)
//              -> minimum over the lookahead window -> release smoothing
//              -> moving average over the same window -> * delayed L, R
// Techniques: the classic lookahead construction: a sliding minimum of
// length n (ba.slidingMin) followed by a moving average of length n
// (ba.slidingMeanp) is never above the gain any sample of the window needs,
// so with the audio delayed by n - 1 samples (@) the output stays under
// the ceiling while the gain curve stays smooth. The release is a one-pole
// that falls instantly and rises slowly, closed with ~. A bargraph shows
// the gain reduction.

declare name "Lookahead Limiter";
declare description "Stereo-linked brickwall limiter with lookahead, ceiling, release and gain-reduction meter";
declare category "effects/dynamics";
declare tags "limiter, brickwall, lookahead, mastering, stereo, true-peak, meter";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

lim(x) = hgroup("Limiter", x);

inputGain = lim(vslider("[0]Input gain [unit:dB]", 0, -12, 24, 0.1)) : ba.db2linear : si.smoo;
ceiling   = lim(vslider("[1]Ceiling [unit:dB]", -1, -24, 0, 0.1)) : ba.db2linear : si.smoo;
release   = lim(vslider("[2]Release [unit:ms] [scale:log]", 80, 5, 1000, 0.1)) / 1000;
meter     = lim(vbargraph("[3]Gain reduction [unit:dB]", -24, 0));

lookahead = 0.002;   // seconds
maxWindow = 1024;    // samples: room for 2 ms up to 384 kHz
n = max(1, min(maxWindow, int(lookahead * ma.SR)));

// gain that would bring this sample exactly to the ceiling (1 if below it)
neededGain(l, r) = min(1, ceiling / max(max(abs(l), abs(r)), 1e-9));

// down at once, up with the release time constant
releaseSmoother = loop ~ _
with {
    p = exp(-1 / (release * ma.SR));
    loop(previous, target) = min(target, p * previous + (1 - p) * target);
};

gainCurve = neededGain
          : ba.slidingMin(n, maxWindow)
          : releaseSmoother
          : ba.slidingMeanp(n, maxWindow);

// meter in dB, attached so it is computed but does not change the gain
withMeter(g) = attach(g, ba.linear2db(g) : meter);

limiter(l, r) = l @ (n - 1) * g, r @ (n - 1) * g
with {
    g = gainCurve(l, r) : withMeter;
};

process = par(i, 2, *(inputGain)) : limiter;
