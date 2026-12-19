// ADSR envelope from primitives, compared with en.adsr
// A linear Attack-Decay-Sustain-Release envelope written as a small state
// machine with the recursion operator, next to the library's en.adsr. Both
// use the same time conventions (attack: 0 to 1, decay: 1 to sustain,
// release: from the level at note-off to 0), so a menu can switch between
// them and two bargraphs show both curves. The hand-made one differs on a
// retrigger: it restarts its attack from the level it has reached, while
// en.adsr restarts from 0, which can click on fast repeated notes.
//
// The state is a pair (level, attacking):
//   - gate on, attacking:  level rises by 1/(A*SR) per sample until 1,
//                          then attacking becomes 0;
//   - gate on, decaying:   level moves towards S by at most (1-S)/(D*SR);
//   - gate off:            level falls by L0/(R*SR), L0 being the level at
//                          the moment the gate went off (ba.latch).
//
// Signal flow: gate -> envelope -> amplitude of a triangle oscillator
// Techniques: a two-signal recursion (step ~ (_, _)), select2 between the
// segments, rising-edge detection with gate > gate', ba.latch, en.adsr,
// attach + vbargraph to display the two envelopes.

declare name "ADSR From Primitives";
declare description "Linear ADSR written as a state machine with ~, compared with en.adsr on a test voice";
declare category "control";
declare tags "envelope, adsr, state machine, recursion, retrigger, en.adsr";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate  = button("[0]gate");
which = nentry("[1]Envelope [style:radio{'Hand-made':0;'en.adsr':1}]", 0, 0, 1, 1);
A = hslider("h:[2]ADSR/[0]Attack [unit:ms] [style:knob]", 20, 1, 2000, 1) / 1000;
D = hslider("h:[2]ADSR/[1]Decay [unit:ms] [style:knob]", 250, 1, 2000, 1) / 1000;
S = hslider("h:[2]ADSR/[2]Sustain [style:knob]", 0.6, 0, 1, 0.01);
R = hslider("h:[2]ADSR/[3]Release [unit:ms] [style:knob]", 400, 1, 4000, 1) / 1000;
freq = hslider("[3]Frequency [unit:Hz] [scale:log]", 220, 50, 2000, 0.1);

// number of samples of a segment, at least one
samples(t) = max(1, t * ma.SR);

adsrHandMade(g) = step ~ (_, _) : (_, !)
with {
    step(level, att) = next, attNext
    with {
        on        = g > 0;
        attacking = on & ((g > g') | att);           // a rising edge restarts the attack
        up        = min(1, level + 1 / samples(A));
        decayRate = max(1 - S, 0.001) / samples(D);  // still moves if S is raised to 1
        toward    = level + max(0 - decayRate, min(decayRate, S - level));
        relStart  = level : ba.latch(1 - on);       // level when the gate went off
        down      = max(0, level - max(relStart, 0.000001) / samples(R));
        next      = select2(on, down, select2(attacking, toward, up));
        attNext   = attacking & (up < 1);
    };
};

envHand = adsrHandMade(gate) : vbargraph("h:[4]Display/Hand-made", 0, 1);
envLib  = en.adsr(A, D, S, R, gate) : vbargraph("h:[4]Display/en.adsr", 0, 1);

env = select2(which, envHand, envLib);

process = os.triangle(freq) * env * 0.5;
