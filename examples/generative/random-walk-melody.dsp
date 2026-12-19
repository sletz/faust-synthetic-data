// Random walk melody
// A melody that wanders: on each beat the note moves a random number of
// steps up or down a pentatonic scale, small steps being much more likely
// than leaps, and bounces back from the bottom and the top of a three-octave
// range. Some beats are rests. A soft triangle voice with a filter envelope
// plays the notes, with an optional glide between them, through a stereo
// reverb.
//
// Signal flow: beat -> random step (held) -> position + step, reflected at
//              the bounds -> pentatonic degree -> pitch (glide)
//              -> triangle -> resonant low-pass with envelope -> reverb
// Techniques: ba.beat as the clock, no.noise held by ba.latch, a cubed random
// value for a bias towards small steps, a stateful walk with ~ and select2,
// reflection at the bounds, ba.selectn for the scale, si.smooth glide,
// os.triangle, fi.resonlp, en.adsr, re.stereo_freeverb.

declare name "Random Walk Melody";
declare description "Self-playing melody: a bounded random walk on a pentatonic scale, with rests, glide and reverb";
declare category "generative";
declare tags "random walk, melody, pentatonic, stochastic, sequencer, generative, ambient";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tempo   = hslider("[0]Tempo [unit:BPM]", 150, 30, 300, 1);
maxStep = hslider("[1]Largest Step", 3, 1, 7, 1);
rests   = hslider("[2]Rests", 0.2, 0, 0.9, 0.01);
root    = hslider("[3]Lowest Note [unit:midi]", 48, 24, 72, 1);
glide   = hslider("[4]Glide [unit:ms]", 20, 1, 500, 1) / 1000;
reverb  = hslider("[5]Reverb", 0.3, 0, 1, 0.01) : si.smoo;
level   = hslider("[6]Level", 0.5, 0, 1, 0.01) : si.smoo;

top = 15;   // three octaves of a 5-note scale

tick = ba.beat(tempo);
random(i) = no.noises(2, i) : ba.latch(tick);   // -1 to 1, new on each beat

// signed step, small values much more likely than large ones
step = int(u * u * u * (maxStep + 0.99)) with { u = random(0); };

reflect(x) = select2(x < 0, select2(x > top, x, 2 * top - x), 0 - x);

position = walk ~ _
with {
    walk(prev) = select2(tick > 0, p, reflect(p + step))
    with { p = prev + (1 - 1') * 7; };   // start in the middle
};

semitone = (0, 2, 4, 7, 9) : ba.selectn(5, position % 5);
note = root + semitone + 12 * int(position / 5);
freq = ba.midikey2hz(note) : si.smooth(ba.tau2pole(glide));

play = tick * (random(1) * 0.5 + 0.5 > rests);

// each note holds the gate for half a beat: a ramp that jumps to 1 and falls
noteGate = (play : max ~ (_ - fall : max(0))) > 0
with { fall = tempo / 60 / (0.5 * ma.SR); };
env = en.adsr(0.005, 0.2, 0.4, 0.3, noteGate);

voice = os.triangle(freq) : fi.resonlp(500 + 3000 * env, 2, 1) : *(env);

// the freeverb combs add up to a gain of about 10: scale the input down
wet = *(0.08) <: _, _ : re.stereo_freeverb(0.82, 0.5, 0.3, 23) : par(c, 2, *(reverb));

process = voice * level <: _, _, wet : ro.interleave(2, 2) : +, + : par(c, 2, ma.tanh);
