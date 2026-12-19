// Multi-tap rhythmic delay
// One delay line read at four positions (taps), each set in sixteenth notes of
// a tempo, with its own level and stereo position, so that a single note turns
// into a rhythmic pattern of echoes spread across the stereo field. A fifth
// read position, the loop length, feeds back into the line and repeats the
// whole pattern, darker each time.
//
// Signal flow: (L + R) / 2 -> (+ feedback) -> delay line -> 4 taps -> level
//              and pan per tap -> sum to stereo; loop tap -> low-pass
//              -> * feedback -> back into the line; output = dry + mix * taps
// Techniques: de.fdelay read several times from the same signal (the compiler
// shares one buffer), par and sum over the taps, ba.take to pick each tap's
// default from a list, sp.panner for the pan, si.smooth with ba.tau2pole so
// that tempo or step changes glide instead of clicking.

declare name "Multi-Tap Delay";
declare description "Four-tap tempo-synced rhythmic delay with per-tap level and pan and a looping feedback";
declare category "effects/delays";
declare tags "delay, multi-tap, rhythmic, tempo, stereo, feedback";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

NTAPS = 4;

bpm      = hslider("h:[0]Main/[0]Tempo [unit:bpm]", 120, 40, 240, 0.1);
loopLen  = hslider("h:[0]Main/[1]Loop [unit:16th]", 16, 1, 32, 1);
feedback = hslider("h:[0]Main/[2]Feedback", 0.35, 0, 0.9, 0.01);
tone     = hslider("h:[0]Main/[3]Tone [unit:Hz] [scale:log]", 4000, 300, 16000, 1);
mix      = hslider("h:[0]Main/[4]Mix", 0.5, 0, 1, 0.01) : si.smoo;

// default pattern: a dotted-eighth / quarter feel, alternating sides
defSteps  = (3, 6, 10, 12);
defLevels = (0.8, 0.6, 0.5, 0.4);
defPans   = (0.15, 0.85, 0.3, 0.7);

tapStep(i)  = hslider("h:[1]Taps/v:Tap %j/[0]Step [unit:16th]", ba.take(j, defSteps), 1, 32, 1)
with { j = i + 1; };
tapLevel(i) = hslider("h:[1]Taps/v:Tap %j/[1]Level", ba.take(j, defLevels), 0, 1, 0.01) : si.smoo
with { j = i + 1; };
tapPan(i)   = hslider("h:[1]Taps/v:Tap %j/[2]Pan", ba.take(j, defPans), 0, 1, 0.01) : si.smoo
with { j = i + 1; };

MAXDELAY = 2 ^ 19; // samples: 32 sixteenths at 40 bpm is 12 s at 44.1 kHz

// length of one sixteenth note in samples, followed by a glide of 50 ms
sixteenth = 60 / bpm / 4 * ma.SR;
glide = si.smooth(ba.tau2pole(0.05));
stepsToSamples(n) = n * sixteenth : glide;

tap(n) = de.fdelay(MAXDELAY, stepsToSamples(n));

// the four taps, each panned, summed into a stereo pair
taps = _ <: par(i, NTAPS, tap(tapStep(i)) : *(tapLevel(i)) : sp.panner(tapPan(i)))
     :> _, _;

// first output: the loop tap (goes back through ~); then the stereo taps
line = + <: (tap(loopLen) : fi.lowpass(1, tone)), taps;

echoes = line ~ *(feedback) : !, _, _;

process(l, r) = (l + r) / 2 : echoes : *(mix), *(mix) : +(l), +(r) : *(0.7), *(0.7);
