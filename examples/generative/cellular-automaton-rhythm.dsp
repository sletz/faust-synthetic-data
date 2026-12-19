// Cellular automaton rhythm
// A rhythm generator driven by a one-dimensional cellular automaton
// (Wolfram's elementary automata). A row of 16 cells, one per sixteenth
// note, is stored as the bits of an integer. The sequencer plays the row
// step by step: a live cell strikes a tuned wooden bar whose pitch depends
// on the step, and a live cell with no live neighbour also hits a low drum.
// At the end of each bar the whole row evolves by the chosen rule (each
// cell's next state is the bit of the rule number selected by its
// three-cell neighbourhood), so the pattern changes every bar: rule 90
// draws a Sierpinski triangle, rule 30 is chaotic, rule 110 grows
// structures. A row that dies out is reseeded.
//
// Signal flow: tempo -> step clock (16 steps) -> bar tick -> next generation
//              (bit operations, held between bars) -> cell at current step
//              -> bar voice (pitch per step, pan per step) + low drum
// Techniques: integer bit operations (<<, >>, &, |) to compute a generation
// with sum over 16 cells, a state updated once per bar with ~ and select2,
// the 1 - 1' impulse for the seed, pm.modeFilter bars, a phase-reset sine
// drum, hbargraph to show the current row.

declare name "Cellular Automaton Rhythm";
declare description "Rhythm and melody from an elementary cellular automaton evolving once per bar";
declare category "generative";
declare tags "cellular automaton, wolfram, rule 30, rhythm, sequencer, bitwise, generative";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rule   = nentry("[0]Rule", 90, 0, 255, 1) : int;
seed   = nentry("[1]Seed", 1, 1, 65535, 1) : int;   // bit k = cell k alive
tempo  = hslider("[2]Tempo [unit:BPM]", 110, 40, 200, 1);
root   = hslider("[3]Root [unit:midi]", 60, 36, 84, 1);
barLvl = hslider("[4]Bars", 0.6, 0, 1, 0.01) : si.smoo;
drumLvl = hslider("[5]Drum", 0.6, 0, 1, 0.01) : si.smoo;

W = 16;   // cells, one per step

//----------------------------- clock ---------------------------------------
position = (+(tempo * 4 / 60 / ma.SR) : fmod(_, W)) ~ _;
step = int(position);
first = 1 - 1';
tick = (step != step') | first;
barTick = tick & (step == 0);

//----------------------------- automaton -----------------------------------
bit(x, k) = (x >> k) & 1;

nextGeneration(s) = sum(i, W, bit(rule, pattern(i)) << i)
with {
    // three-cell neighbourhood of cell i, wrapping around the row
    pattern(i) = (bit(s, (i + 1) % W) << 2) | (bit(s, i) << 1) | bit(s, (i + W - 1) % W);
};

row = evolve ~ _ : hbargraph("[6]Row", 0, 65535)
with {
    evolve(prev) = select2(first, select2(barTick, prev, alive(nextGeneration(prev))), seed);
    alive(n) = select2(n == 0, n, seed);   // reseed a dead row
};

cell(k) = bit(row, (step + k + W) % W);   // k = 0: current step

//----------------------------- voices --------------------------------------
barHit = tick * cell(0);
drumHit = barHit * (1 - cell(1)) * (1 - cell(-1));

// wooden bar: two modes (1 and 3.9 times the pitch) of a struck bar
pentatonic = (0, 2, 4, 7, 9);
barPitch = ba.midikey2hz(root + (pentatonic : ba.selectn(5, step % 5)) + 12 * int(step / 5));
woodBar = barHit <: pm.modeFilter(barPitch, 0.5, 1), pm.modeFilter(barPitch * 3.9, 0.15, 0.4)
        :> *(0.5) : sp.panner(step / (W - 1));

drum = sin(2 * ma.PI * phase) * decay(0.3)
with {
    decay(t60) = drumHit : max ~ *(ba.tau2pole(t60 / 6.91));
    f = 55 * (1 + 2 * decay(0.04));
    phase = (f / ma.SR) : (+ : ma.frac) ~ *(1 - drumHit);
};

process = woodBar : par(c, 2, *(barLvl)), (drum * drumLvl <: _, _)
        :> par(c, 2, ma.tanh);
