// Noise colors
// Five noise generators with different spectra, selected by a menu: white
// (flat spectrum), pink (-3 dB per octave, equal energy per octave), brown
// (-6 dB per octave, a random walk), violet (+6 dB per octave, the difference
// of white noise) and velvet noise (sparse random impulses of random sign,
// one per grid cell, perceived as smooth noise at high densities).
//
// Signal flow: white noise -> (pink filter | leaky integrator | difference |
//              velvet impulse generator) -> crossfading selector -> level
// Techniques: no.noise and no.pink_noise_m from the library; brown noise as a
// leaky integrator written with ~; violet noise as a first difference with
// the ' (one-sample delay) operator; velvet noise from primitives: ba.period
// counts the grid cell, ba.latch draws a random position and sign at the start
// of each cell, an impulse is emitted when the counter reaches the position.

declare name "Noise Colors";
declare description "White, pink, brown, violet and velvet noise generators with a crossfading selector";
declare category "synthesizers/oscillators";
declare tags "noise, white noise, pink noise, brown noise, velvet noise, generator";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

color   = nentry("[0]Color [style:menu{'White':0;'Pink':1;'Brown':2;'Violet':3;'Velvet':4}]", 1, 0, 4, 1);
density = hslider("[1]Velvet Density [unit:Hz] [scale:log]", 2000, 50, 20000, 1);
level   = hslider("[2]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

white  = no.noise * 0.5;
pink   = no.pink_noise_m * 0.5;
// leaky integrator: the pole just below 1 keeps the walk from drifting away; a
// time constant and a gain in sqrt(1 - pole^2) give the same corner (23 Hz) and
// the same level at every sample rate
brown  = no.noise * 0.775 * sqrt(1 - pole ^ 2) : + ~ *(pole) : fi.dcblocker
with { pole = ba.tau2pole(0.007); };
violet = no.noise * 0.3 <: _ - _';

// velvet noise: one impulse of random sign at a random place in each cell
velvet = ba.if(count == position, sign, 0)
with {
    cell     = max(2, int(ma.SR / density));       // cell length in samples
    count    = ba.period(cell);                      // 0 .. cell-1
    start    = count == 0;                           // first sample of a cell
    position = no.noises(2, 0) * 0.5 + 0.5 : ba.latch(start) : *(cell - 1) : int;
    positive = (no.noises(2, 1) : ba.latch(start)) >= 0;
    sign     = 2 * positive - 1;                      // +1 or -1
};

process = ba.selectmulti(int(ma.SR / 50), (white, pink, brown, violet, velvet), int(color)) * level;
