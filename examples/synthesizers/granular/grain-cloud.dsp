// Grain cloud
// A granular synthesizer that needs no sound file: a 1.5 second buffer is
// computed when the program starts (four bell-like notes, each with its own
// decay), and eight overlapping grains read it. Each grain picks, when it
// starts, a random position around the "Position" control, a random pitch
// around the "Pitch" control, and a random place in the stereo field. The
// result goes from a smeared copy of the buffer to a shimmering cloud.
//
// Signal flow: internal buffer (rdtable, filled at init)
//              8 grain slots: phasor -> start of grain -> latch random
//              position / pitch / pan -> read buffer -> Hann window -> pan
//              -> sum -> stereo output
// Techniques: rdtable initialized from an expression of the sample index
// (ba.time), linear interpolation between two table reads, par over grain
// slots with evenly offset phasors, ba.latch to sample no.noises once per
// grain, a Hann window, sp.panner.

declare name "Grain Cloud";
declare description "Granular synthesizer over an internal generated buffer, with random grain positions, pitches and panning";
declare category "synthesizers/granular";
declare tags "granular, grains, cloud, rdtable, random, texture, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

position = hslider("[0]Position", 0.3, 0, 1, 0.001) : si.smoo;
spread   = hslider("[1]Position Spread", 0.1, 0, 1, 0.001);
grainMs  = hslider("[2]Grain Size [unit:ms]", 120, 10, 500, 1);
pitch    = hslider("[3]Pitch [unit:st]", 0, -24, 24, 0.1);
jitter   = hslider("[4]Pitch Jitter [unit:st]", 0.3, 0, 12, 0.01);
width    = hslider("[5]Stereo Width", 0.7, 0, 1, 0.01);
level    = hslider("[6]Level", 0.9, 0, 1, 0.01) : si.smoo;

//----------------------------- the buffer ----------------------------------
size = 65536;   // samples, about 1.5 s at 44.1 kHz

// four notes, a quarter of the buffer each; computed once at init
source = sum(h, 3, sin(2 * ma.PI * f * (h + 1) * i / 44100) / (h + 1)) * env * 0.6
with {
    i = ba.time;
    quarter = size / 4;
    note = int(i / quarter);                  // 0, 1, 2, 3
    f = 220 * pow(2, ((note * 7) % 12) / 12); // a chain of fifths, folded
    env = exp(-4 * fmod(i, quarter) / quarter);
};

// read at a fractional index, wrapped into the buffer
readBuffer(x) = rd(i0) * (1 - fr) + rd(i0 + 1) * fr
with {
    xw = fmod(fmod(x, size) + size, size);
    i0 = int(xw);
    fr = xw - i0;
    rd(k) = rdtable(size, source, int(k) % size);
};

//----------------------------- the grains ----------------------------------
G = 8;   // grain slots

grainLen = grainMs * ma.SR / 1000;      // samples
master = os.lf_sawpos(1000 / grainMs);  // one cycle per grain duration

grain(k) = readBuffer(start + phase * grainLen * ratio) * window
         : sp.panner(0.5 + 0.5 * width * pan)
with {
    phase = ma.frac(master + k / G);    // this slot's position in its grain
    begins = phase < phase';            // one sample at the start of a grain
    hold(x) = x : ba.latch(begins);
    start = (position + spread * hold(no.noises(3 * G, k))) * size;
    ratio = ba.semi2ratio(pitch + jitter * hold(no.noises(3 * G, G + k)));
    pan = hold(no.noises(3 * G, 2 * G + k));
    window = 0.5 - 0.5 * cos(2 * ma.PI * phase);
};

// G Hann windows evenly spaced add up to G/2, and the panner halves each side
process = par(k, G, grain(k)) :> par(c, 2, *(4 / G * level));
