// Multi-stage breakpoint envelope
// An envelope made of four segments before its sustain, each with a time
// and a target level, followed by a release: enough for a sharp attack, a
// fall, a second swell and a slow settle, as on the multi-stage envelopes of
// FM and modular synthesizers. The breakpoints are a Faust list of
// (time, level) pairs, and the curve is evaluated by a recursive function
// that walks the list with pattern matching: if the time elapsed since the
// note started is shorter than the first segment, interpolate inside it,
// otherwise subtract its duration and look at the rest of the list. After
// the last breakpoint the envelope holds that level while the gate is on.
// The first segment starts from the level the envelope had when the gate
// rose, so that a retriggered note does not click; the release falls
// linearly from the level it had when the gate fell.
//
// Signal flow: gate -> (time since note-on, time since note-off)
//              -> breakpoint function -> envelope -> saw voice level and
//              filter cutoff
// Techniques: pattern matching on a list of pairs, counters written with ~,
// ba.latch to remember the start levels, the envelope fed back to itself
// (~) to read its own previous value, fi.lowpass on a sawtooth.

declare name "Multi-Stage Envelope";
declare description "Four-segment breakpoint envelope walked by pattern matching, with sustain and release";
declare category "control";
declare tags "envelope, breakpoint, multi-stage, pattern matching, list, sustain";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate = button("[0]gate");

stage(i, t, l) = hslider("h:[1]Time [unit:ms]/Stage %i [style:knob]", t, 1, 3000, 1) / 1000,
                 hslider("h:[2]Level/Stage %i [style:knob]", l, 0, 1, 0.01);

// (time in seconds, level) of each segment, in order
breakpoints = stage(1, 8, 1), stage(2, 120, 0.35), stage(3, 400, 0.8), stage(4, 1500, 0.45);

release = hslider("[3]Release [unit:ms]", 600, 1, 5000, 1) / 1000;
freq    = hslider("[4]Frequency [unit:Hz] [scale:log]", 110, 40, 1000, 0.1);
filterAmount = hslider("[5]Filter amount [unit:Hz]", 3000, 0, 8000, 1);

// value at time t of the segments, starting from level `from`
bpf(t, from, ((dt, l), rest)) = select2(t < dt, bpf(t - dt, l, rest), from + (l - from) * t / dt);
bpf(t, from, (dt, l))         = select2(t < dt, l, from + (l - from) * t / dt);

// seconds since g became true, 0 while g is false
elapsed(g) = (+(1) : *(g)) ~ _ : /(ma.SR);

envelope = loop ~ _
with {
    loop(prev) = select2(gate > 0, released, attackPart)
    with {
        onLevel    = prev : ba.latch(gate > 0);     // level when the note started
        offLevel   = prev : ba.latch(gate == 0);    // level when the note ended
        attackPart = bpf(elapsed(gate > 0), onLevel, breakpoints);
        released   = offLevel * max(0, 1 - elapsed(gate == 0) / max(release, 0.001));
    };
};

voice(env) = os.sawtooth(freq) : fi.lowpass(2, min(100 + filterAmount * env, 0.45 * ma.SR)) : *(env * 0.4);

process = envelope <: attach(_, vbargraph("[6]Envelope", 0, 1)) : voice;
