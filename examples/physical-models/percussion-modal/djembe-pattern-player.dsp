// Djembe pattern player
// A drum machine for one djembe played with the three classic hand strokes:
// the bass (open palm in the middle of the skin, low and soft), the tone
// (fingers near the edge, round and pitched) and the slap (fingers loose at
// the edge, high and sharp). Each stroke is a pm.djembe modal model with its
// own tuning, strike position and strike sharpness, and plays its line of a
// 16-step pattern. Two patterns are stored; the menu switches between them.
//
// The patterns are waveform{} tables of velocities (0 = rest), one table per
// stroke, 32 entries: steps 0-15 hold the first pattern, 16-31 the second.
// Pattern matching gives each stroke its parameters and its table: `stroke`
// and `pattern` are called with the stroke number 0, 1 or 2 inside a par, so
// the choice is made at compile time.
//
// In pm.djembe the strike is a band-passed noise burst: the strike position
// moves the band from dark (middle) to bright (edge); the modes themselves do
// not depend on it. The strike "sharpness" sets the burst's length (a rise
// and a fall of 2 ms x sharpness each): a larger value is a longer, fuller
// hit, a smaller one a short click.
//
// Signal flow: tempo -> step clock (ba.pulse) and step number (ba.period)
//              -> 3 x (rdtable of the stroke's pattern -> velocity
//              -> trigger and gain -> pm.djembe) -> mix -> stereo spread
// Techniques: case { } returning parameter tuples and waveform{} tables,
// rdtable indexed by pattern * 16 + step, ba.pulse and ba.period with a
// whole number of samples per step, par over the strokes.

declare name "Djembe Pattern Player";
declare description "16-step djembe groove machine with bass, tone and slap strokes from pm.djembe and waveform{} patterns";
declare category "physical-models/percussion-modal";
declare tags "djembe, hand drum, pattern, sequencer, waveform, pattern matching, modal, pm.djembe";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tempo   = hslider("[0]Tempo [unit:BPM]", 104, 60, 180, 0.1);
pat     = nentry("[1]Pattern [style:menu{'groove 1':0;'groove 2':1}]", 0, 0, 1, 1);
tuning  = hslider("[2]Tuning [unit:Hz]", 80, 50, 160, 0.1);
spread  = hslider("[3]Stereo Spread", 0.5, 0, 1, 0.01) : si.smoo;
level   = hslider("[4]Level [unit:dB]", 0, -60, 6, 0.1) : ba.db2linear : si.smoo;

// stroke parameters: (frequency ratio to the tuning, strike position,
// strike sharpness, gain), chosen by pattern matching on the stroke number
stroke = case {
    (0) => (1.0, 0.05, 0.9, 1.0);   // bass: middle of the skin, long dark burst
    (1) => (2.2, 0.55, 0.5, 0.8);   // tone: towards the edge
    (2) => (3.5, 0.95, 0.15, 0.9);  // slap: at the edge, short bright burst
};

// velocities, 16 steps of groove 1 then 16 steps of groove 2
pattern = case {
    (0) => waveform{1,0,0,0, 0,0,0,0, 1,0,0,0.6, 0,0,0,0,   1,0,0,0.8, 0,0,0,0, 1,0,0,0, 0,0,0.7,0};
    (1) => waveform{0,0,1,0.7, 0,0,0.8,0, 0,0,1,0.7, 0,0,0.8,0,   0,0.8,0,0, 0,1,0.7,0, 0,0.8,0,0, 0,1,0,0};
    (2) => waveform{0,0,0,0, 1,0,0,0, 0,0,0,0, 1,0,0,0.7,   0,0,0,0, 1,0,0,0.8, 0,0,1,0, 1,0,0,0};
};

// clock: a whole number of samples per sixteenth note
P = int(ma.SR * 60 / tempo / 4);
stepClock = ba.pulse(P);                   // 1 at the start of each step
stepNum   = int(ba.period(16 * P) / P);    // 0..15, aligned with the clock

// one stroke: read its velocity, fire pm.djembe when it is not a rest
hand(s) = pm.djembe(tuning * ratio, pos, sharp, g * vel, stepClock * (vel > 0))
with {
    ratio = stroke(s) : _, !, !, !;
    pos   = stroke(s) : !, _, !, !;
    sharp = stroke(s) : !, !, _, !;
    g     = stroke(s) : !, !, !, _;
    vel   = rdtable(pattern(s), int(pat) * 16 + stepNum);
};

// bass in the centre, tone and slap to either side
pan(s) = _ <: *(sqrt(1 - p)), *(sqrt(p))
with { p = 0.5 + spread * (0.5 * (s - 1)) * 0.8; };

process = par(s, 3, hand(s) : pan(s)) :> *(level), *(level);
