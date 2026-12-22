// Player computed at a control rate
// What a musician does to a held note, on a simple solo voice: a vibrato that
// waits before it starts and never beats quite evenly, a pitch and a level
// that drift, a short accent at the start of each note. None of this needs a
// new value on every sample: the whole player runs once every 32 samples in
// an `ondemand`, and its two outputs are smoothed on the way out.
//
// Two traps of a slow clock are shown here.
// An event can fall between two runs. The start of a note is true for one
// sample, and the player looks at one sample in 32: read directly, 31 starts
// out of 32 would be missed. The event is therefore kept (`keep`) until the
// player has run. (Reading the edge of the gate inside the player is no
// better: a key released and pressed again between two runs goes unseen.)
// And time runs at another speed. Inside, `~` advances once per run: a rate
// in hertz is divided by the control rate, not by ma.SR, and a library filter
// or oscillator, which uses ma.SR, would run 32 times too slowly.
//
// Needs faust-rs: `ondemand` is not in faust 2.98 (`declare compiler`).
//
// Signal flow: gate -> note start -> keep -> ondemand(player) -> pitch in
//              cents, level -> smoothing -> sawtooth -> low-pass -> gain
// Techniques: ondemand at a fixed control rate, an event latched until it is
// taken, random walks (noise through a one-pole filter) and a phase
// accumulator written for the control rate, no.noises for independent draws.

declare name "Control-Rate Player";
declare description "Solo voice with a delayed uneven vibrato, drifts and accents, computed every 32 samples under ondemand";
declare category "control";
declare tags "vibrato, humanize, random walk, control rate, ondemand, event, latch, monophonic, faust-rs";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare compiler "faust-rs";
declare options "[midi:on][nvoices:1]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 50, 2000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

rate   = hslider("h:Vibrato/[0]Rate [unit:Hz]", 5.4, 2, 9, 0.01);
depth  = hslider("h:Vibrato/[1]Depth [unit:cents]", 22, 0, 100, 0.1);
delay  = hslider("h:Vibrato/[2]Delay [unit:s]", 0.35, 0, 2, 0.01);
human  = hslider("h:Player/[0]Human [tooltip:how far everything wanders; 0 is a machine]", 0.5, 0, 1, 0.01);
accent = hslider("h:Player/[1]Accent [unit:dB]", 4, 0, 12, 0.1);

CONTROL = 32;                      // samples between two runs of the player
controlRate = ma.SR / CONTROL;
tick = ba.time % CONTROL == 0;

// a start of note, kept until a run of the player has seen it: `taken` is
// true on the sample after a run
starts = (gate > 0) & (gate' <= 0);
keep(event) = loop ~ _
with {
    taken = tick';
    loop(pending) = event | (pending & (1 - taken));
};

// The player, one run per control period. Its inputs are the event and the
// controls; it returns a pitch offset in cents and a gain.
player(start, vibRate, vibDepth, vibDelay, wander, accentDb) = cents, level
with {
    // seconds since the start of the note
    age = (\(a).(select2(start, a + 1 / controlRate, 0))) ~ _;

    // a value that wanders around 0, renewed over about `seconds`; the gain
    // keeps its spread the same whatever the time
    walk(i, seconds) = no.noises(4, i) : *(sqrt(1 - p * p) * 1.7) : + ~ *(p)
    with { p = exp(-1 / (seconds * controlRate)); };

    // the vibrato starts its cycle with the note, grows after the delay, and
    // changes speed by up to about a tenth
    speed = vibRate * (1 + 0.1 * wander * walk(0, 0.4));
    phase = (\(ph).(select2(start, ma.frac(ph + speed / controlRate), 0))) ~ _;
    swell = min(1, max(0, (age - vibDelay) / 0.4));
    vibrato = sin(2 * ma.PI * phase) * swell * vibDepth * (1 + 0.3 * wander * walk(1, 0.6));

    cents = vibrato + 6 * wander * walk(2, 1.2);
    level = ba.db2linear(accentDb * exp(0 - age / 0.08) + 1.5 * wander * walk(3, 0.5));
};

played = (tick, keep(starts), rate, depth, delay, human, accent) : ondemand(player);

// the outputs hold for a control period: a short smoothing removes the steps
smoothed = played : par(i, 2, si.smooth(ba.tau2pole(0.002)));

voice(cents, level) = os.sawtooth(freq * ba.cent2ratio(cents)) * loud
                    : fi.lowpass(2, min(0.45 * ma.SR, freq * (2 + 5 * loud)))
with {
    loud = level * gain * en.asr(0.03, 1, 0.12, gate);
};

process = smoothed : voice : *(0.4) <: _, _;
