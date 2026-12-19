// Drum machine
// A small self-contained drum machine: a 16-step sequencer clocked at the
// tempo plays three synthesized voices (kick, snare, hi-hat). Four patterns
// per voice are stored as tables of 0s and 1s; the "Pattern" control picks
// one. The machine runs as soon as it starts; the "Stop" box silences it and
// rewinds it to the first step.
//
// Signal flow: tempo -> step phasor (16 steps) -> tick on each new step
//              -> pattern tables (step + 16 * pattern) -> one trigger per voice
//              -> kick, snare, hat voices -> stereo mix
// Techniques: a phasor counting steps written with ~ and fmod, a tick on each
// change of the integer step (plus the 1 - 1' impulse at time 0 for the
// first step), patterns stored with waveform and read with rdtable,
// exponential envelopes as max ~ *(pole), voices from sines and noise.

declare name "Drum Machine";
declare description "16-step drum machine with internal clock, four patterns and kick, snare and hat voices";
declare category "synthesizers/drums";
declare tags "drum machine, sequencer, 16 steps, tempo, kick, snare, hi-hat, pattern";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

stop    = checkbox("[0]Stop");
tempo   = hslider("[1]Tempo [unit:BPM]", 112, 60, 200, 1);
pattern = nentry("[2]Pattern", 0, 0, 3, 1);
kickLvl  = hslider("[3]Kick", 0.8, 0, 1, 0.01) : si.smoo;
snareLvl = hslider("[4]Snare", 0.5, 0, 1, 0.01) : si.smoo;
hatLvl   = hslider("[5]Hat", 0.3, 0, 1, 0.01) : si.smoo;

//----------------------------- clock ---------------------------------------
// position in steps, from 0 to 16; four steps per beat
stepsPerSample = tempo * 4 / 60 / ma.SR;
position = (+(stepsPerSample) : fmod(_, 16) : *(1 - stop)) ~ _;
step = int(position);
tick = ((step != step') | (1 - 1')) & (1 - stop);   // one sample per step

//----------------------------- patterns ------------------------------------
// four patterns of 16 steps each, one table per voice
kickTable = waveform{
    1,0,0,0, 1,0,0,0, 1,0,0,0, 1,0,0,0,   // four on the floor
    1,0,0,0, 0,0,1,0, 0,0,1,0, 0,0,0,0,   // broken beat
    1,0,0,1, 0,0,1,0, 0,1,0,0, 1,0,0,0,   // syncopated
    1,0,0,0, 0,0,0,0, 1,0,1,0, 0,0,0,0    // half time
};
snareTable = waveform{
    0,0,0,0, 1,0,0,0, 0,0,0,0, 1,0,0,0,
    0,0,0,0, 1,0,0,0, 0,0,0,0, 1,0,0,1,
    0,0,0,0, 1,0,0,0, 0,0,0,1, 1,0,0,0,
    0,0,0,0, 0,0,0,0, 1,0,0,0, 0,0,0,0
};
hatTable = waveform{
    1,0,1,0, 1,0,1,0, 1,0,1,0, 1,0,1,0,
    1,1,1,1, 1,1,1,1, 1,1,1,1, 1,1,1,1,
    0,0,1,0, 0,0,1,0, 0,0,1,0, 0,0,1,1,
    1,0,1,1, 1,0,1,0, 1,0,1,1, 1,0,1,0
};

hit(table) = tick * (table, (step + 16 * int(pattern)) : rdtable);

//----------------------------- voices --------------------------------------
decayEnv(t60, trig) = trig : max ~ *(ba.tau2pole(t60 / 6.91));

kick = sin(2 * ma.PI * phase) * decayEnv(0.35, t)
with {
    t = hit(kickTable);
    freq = 48 * (1 + 3 * decayEnv(0.05, t));
    phase = (freq / ma.SR) : (+ : ma.frac) ~ *(1 - t);   // reset on each hit
};

snare = (0.6 * noiseBand + 0.4 * os.osc(190)) * decayEnv(0.18, hit(snareTable))
with { noiseBand = no.noise : fi.highpass(2, 1500); };

hat = no.noises(2, 1) : fi.highpass(3, 7000) : *(decayEnv(0.05, hit(hatTable)));

//----------------------------- mix -----------------------------------------
center = kick * kickLvl + snare * snareLvl;
process = center + hat * hatLvl * 0.6, center + hat * hatLvl
        : par(i, 2, *(0.7) : ma.tanh);
