// Tempo-synced LFO with seven shapes (auto-filter)
// A low-frequency oscillator locked to a tempo in BPM and a note division,
// with seven shapes, a phase offset between the left and right channels and
// a reset button, driving the cutoff of a resonant low-pass filter on a
// stereo input. Its period is a whole number of beats or a fraction of one:
//   frequency = BPM / 60 / (beats per cycle)
// with 4 beats for a whole note, 1 for a quarter, 1/3 for a quarter-note
// triplet, 3/2 for a dotted quarter...
//
// All shapes come from one phase ramp in [0, 1):
//   sine, triangle, ramp up, ramp down, square, sample-and-hold (a new
//   random value each cycle), smoothed random (the same values, glided).
// Each channel adds its own phase offset to the ramp before shaping, so the
// two filters can move together, in opposition or in quadrature.
//
// Signal flow: tempo, division -> phase ramp (+ offset per channel)
//              -> shape -> cutoff = base * 2^(depth * lfo) -> fi.resonlp
// Techniques: a phase accumulator with reset written with ~ and ma.frac,
// shapes as small functions of the phase selected by ba.selectn, wrap
// detection (phase < phase') to clock the random values, ba.latch,
// si.smooth for the glide, style:menu for the division and the shape.

declare name "Tempo-Synced LFO";
declare description "Tempo-synced LFO with seven shapes and stereo phase offset driving a resonant auto-filter";
declare category "control";
declare tags "lfo, tempo, sync, bpm, auto-filter, sample and hold, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

bpm      = hslider("h:[0]Clock/[0]Tempo [unit:BPM]", 120, 40, 240, 0.1);
division = nentry("h:[0]Clock/[1]Division [style:menu{'1 bar':0;'1/2':1;'1/4':2;'1/8':3;'1/16':4;'1/4 dotted':5;'1/8 dotted':6;'1/4 triplet':7;'1/8 triplet':8}]", 3, 0, 8, 1);
reset    = button("h:[0]Clock/[2]Reset");
shape    = nentry("h:[1]LFO/[0]Shape [style:menu{'Sine':0;'Triangle':1;'Ramp up':2;'Ramp down':3;'Square':4;'Sample and hold':5;'Smooth random':6}]", 0, 0, 6, 1);
offset   = hslider("h:[1]LFO/[1]Stereo offset [unit:deg]", 90, 0, 180, 1) / 360;
depth    = hslider("h:[1]LFO/[2]Depth [unit:oct]", 2, 0, 4, 0.01) : si.smoo;
cutoff   = hslider("h:[2]Filter/[0]Cutoff [unit:Hz] [scale:log]", 600, 80, 5000, 1) : si.smoo;
q        = hslider("h:[2]Filter/[1]Resonance", 3, 0.7, 10, 0.01) : si.smoo;

// length of one LFO cycle in beats, for each entry of the Division menu
beats = (4, 2, 1, 0.5, 0.25, 1.5, 0.75, 2/3, 1/3) : ba.selectn(9, division);
lfoFreq = bpm / 60 / beats;

// phase ramp in [0, 1); the reset button holds it at 0
phasor(f) = (+(f / ma.SR) : ma.frac) ~ *(1 - reset);

// the shapes, from a phase in [0, 1), in [-1, 1]
sine(p)     = sin(2 * ma.PI * p);
triangle(p) = 1 - 4 * abs(p - 0.5);
rampUp(p)   = 2 * p - 1;
rampDown(p) = 1 - 2 * p;
square(p)   = select2(p < 0.5, -1, 1);
newCycle(p) = p < p';                                 // the ramp has wrapped
sampleHold(p, seed) = no.noises(2, seed) : ba.latch(newCycle(p));
smoothRandom(p, seed) = sampleHold(p, seed) : si.smooth(ba.tau2pole(0.25 / lfoFreq));

lfo(p, seed) = sine(p), triangle(p), rampUp(p), rampDown(p), square(p),
               sampleHold(p, seed), smoothRandom(p, seed) : ba.selectn(7, shape);

channel(k) = fi.resonlp(fc, q, 1) : *(0.5)
with {
    p  = ma.frac(phasor(lfoFreq) + k * offset);
    fc = cutoff * 2 ^ (depth * lfo(p, k)) : min(0.4 * ma.SR);
};

process = channel(0), channel(1);
