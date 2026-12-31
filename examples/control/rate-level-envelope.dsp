// Rate/level envelope
// The envelope of the mid-1980s digital synthesizers: up to eight steps,
// each a level to reach and a rate to move at, instead of a time to take.
// A step moves the envelope by a fixed amount per sample toward its level;
// when the level is reached, the next step begins. One step is the sustain
// point: while the key is held, the envelope waits there. The last step used
// (End step) always falls to 0 and is the release; a key released at the
// sustain point plays the steps after it, a key released earlier jumps to
// the last step.
// The state is the value, the step, a running flag, and the target and
// increment of the step, which are read from the panel when the step begins
// (as the chips did) and again every 32 samples while the key is held, so a
// knob turned during a note reaches it, but a released note goes on as it
// was released. A new note starts from the value the envelope has (no
// click), not from 0.
//
// Signal flow: gate -> rate/level state machine -> envelope -> sawtooth level
//              and low-pass cutoff
// Techniques: a recursion on five signals (~ with a tuple), ba.selectn to
// read the step's rate and level, par to build the eight sliders of a row,
// edges of the gate with ', a counter of 32 samples, os.sawtooth and
// fi.lowpass.

declare name "Rate/Level Envelope";
declare description "Eight-step rate/level envelope with a sustain point, an end step and live retargeting, on a sawtooth voice";
declare category "control";
declare tags "envelope, rate, level, multi-stage, sustain, state machine, recursion, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 2000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

steps = 8;

// The default shape: a fast attack, a fall to the sustain level at step 2,
// a slow release.
rateInit = (95, 55, 35, 50, 50, 50, 50, 50);
levelInit = (99, 60, 0, 0, 0, 0, 0, 0);

rates = par(j, steps, vslider("h:Envelope/h:[1]Rate/%j [style:knob][tooltip:speed of step %j: 0 slow (20 s full scale), 99 fast (0.5 ms)]",
                              ba.take(j + 1, rateInit), 0, 99, 1));
levels = par(j, steps, vslider("h:Envelope/h:[2]Level/%j [style:knob][tooltip:level reached by step %j]",
                               ba.take(j + 1, levelInit), 0, 99, 1));
sustain = nentry("h:Envelope/[3]Sustain step [tooltip:the step where a held key waits; below the end step]", 1, 0, 7, 1);
endStep = nentry("h:Envelope/[4]End step [tooltip:number of steps used; the last one falls to 0]", 3, 1, 8, 1);
brightness = hslider("h:Envelope/[5]Brightness [unit:Hz][scale:log]", 4000, 100, 12000, 1) : si.smoo;

// seconds to cross the whole range, from 20 s (rate 0) to 0.5 ms (rate 99)
seconds(r) = 20.0 * pow(0.0005 / 20.0, r / 99.0);

envelope = loop ~ (_, _, _, _, _) : (_, !, !, !, !)
with {
    last = int(endStep) - 1;
    sus = int(sustain);

    // what a step aims at and how fast it goes: the last step falls to 0
    targetOf(s) = ba.if(s >= last, 0.0, (levels : ba.selectn(steps, s)) / 99.0);
    incrementOf(s) = 1.0 / (seconds(rates : ba.selectn(steps, s)) * ma.SR);

    on = gate > gate';
    off = gate < gate';
    count = (+(1) : %(32)) ~ _;
    follows = count == 0;

    // v value, s step, run 1 while the envelope moves or waits, t target,
    // i increment
    loop(v, s, run, t, i) = v1, s2, run2, t2, i2
    with {
        // release: from the step after the sustain point if the envelope
        // waits there, else from the last step
        waiting = (s == sus) & (v == t);
        releases = off & (run > 0);
        s1 = ba.if(on, 0, ba.if(releases, ba.if(waiting, s + 1, last), s));
        run1 = ba.if(on, 1, run);
        // a step begins: take its target and increment from the panel
        enters = on | releases | (follows & (gate > 0) & (run1 > 0));
        t1 = ba.if(enters, targetOf(s1), t);
        i1 = ba.if(enters, incrementOf(s1), i);

        // move toward the target; when it is reached, the next step begins
        distance = t1 - v;
        moving = abs(distance) > i1;
        v1 = ba.if(run1 > 0, ba.if(moving, v + ba.if(distance > 0, i1, 0 - i1), t1), v);
        arrived = (run1 > 0) & (moving == 0);
        isLast = s1 >= last;
        holds = (gate > 0) & (s1 == sus);
        advances = arrived & (isLast == 0) & (holds == 0);
        run2 = ba.if(arrived & isLast, 0, run1);
        s2 = ba.if(advances, s1 + 1, s1);
        t2 = ba.if(advances, targetOf(s2), t1);
        i2 = ba.if(advances, incrementOf(s2), i1);
    };
};

// The envelope opens the low-pass filter as it raises the level.
// the gain leaves room for chords: four loud notes stay below 1
voice = os.sawtooth(freq) : fi.lowpass(2, 80 + env * brightness) : *(env * gain * 0.3)
with {
    env = envelope;
};

process = voice <: _, _;
