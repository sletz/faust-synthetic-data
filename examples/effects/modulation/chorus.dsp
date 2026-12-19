// Multi-voice stereo chorus
// Thickens a sound as if several players doubled it. Each voice is a copy of
// the input delayed by 10 to 30 ms, with the delay swept slowly by its own
// LFO, so its pitch wavers slightly and its timing drifts against the dry
// sound. Three voices per side have LFO phases 120 degrees apart, and the
// right side is shifted by a further quarter turn, so the two channels never
// move together and the image widens.
//
// Signal flow: L -> 3 modulated delays -> sum -> mix with dry L
//              R -> 3 modulated delays (phases + 90 deg) -> sum -> mix with dry R
// Techniques: de.fdelay (interpolated, as the delay moves continuously),
// os.oscp for LFOs with a phase offset, par and sum over the voices, a
// function of the channel index that sets each side's phases.

declare name "Stereo Chorus";
declare description "Three-voice-per-side stereo chorus with phase-spread LFOs";
declare category "effects/modulation";
declare tags "chorus, modulation, delay, lfo, stereo, ensemble";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

NVOICES = 3;

rate  = hslider("[0]Rate [unit:Hz]", 0.6, 0.05, 5, 0.01);
depth = hslider("[1]Depth [unit:ms]", 4, 0, 10, 0.01) : si.smoo;
delay = hslider("[2]Delay [unit:ms]", 18, 8, 30, 0.1) : si.smoo;
mix   = hslider("[3]Mix", 0.5, 0, 1, 0.01) : si.smoo;

MAXDELAY = 2 ^ 13; // samples: 40 ms at 192 kHz is 7680

// voice v of channel c: its LFO phase is spread over the turn
voice(c, v) = de.fdelay(MAXDELAY, (delay + depth * (1 + lfo) / 2) * ma.SR / 1000)
with {
    phase = 2 * ma.PI * v / NVOICES + c * ma.PI / 2;
    lfo = os.oscp(rate, phase);
};

// all the voices of one channel, summed and scaled
chorus(c) = _ <: par(v, NVOICES, voice(c, v)) :> /(NVOICES);

// dry/wet crossfade, one chain per channel (c = 0 left, c = 1 right)
process = par(c, 2, _ <: *(1 - mix), (chorus(c) : *(mix)) :> _);
