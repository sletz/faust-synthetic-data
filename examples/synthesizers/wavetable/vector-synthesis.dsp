// Vector synthesis
// Four different sound sources sit at the four corners of a square, and a
// point inside the square, moved with an X/Y joystick, sets how much of each
// is heard: at a corner only one source, in the middle an equal blend of the
// four. Vector synthesizers of the late 1980s made the point travel along a
// path during each note; here the point is the joystick position plus a
// circular orbit (an LFO on X and the same LFO a quarter-cycle later on Y)
// and a sweep driven by an envelope toward a chosen corner.
//
// Corners: A (bottom left) a soft triangle, B (bottom right) a detuned saw
// pair, C (top left) a hollow square an octave up, D (top right) a bright
// inharmonic FM tone.
//
// Signal flow: 4 sources -> * bilinear weights (1-x)(1-y), x(1-y),
//              (1-x)y, xy -> sum -> ADSR -> gain
// Techniques: os.triangle, os.sawtooth, os.square and sy.fm as sources;
// bilinear weights that always sum to 1; os.oscp for the quadrature orbit;
// en.adsr for the path sweep and for the amplitude; clamping with max/min.

declare name "Vector Synthesis";
declare description "Four sources mixed by an X/Y joystick with bilinear weights, an orbiting LFO and an envelope path";
declare category "synthesizers/wavetable";
declare tags "vector synthesis, joystick, xy, crossfade, lfo, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 3000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

joyX     = hslider("h:[0]Joystick/[0]X", 0.3, 0, 1, 0.001) : si.smoo;
joyY     = hslider("h:[0]Joystick/[1]Y", 0.3, 0, 1, 0.001) : si.smoo;
orbit    = hslider("h:[1]Path/[0]Orbit Radius", 0.25, 0, 0.5, 0.01) : si.smoo;
orbitHz  = hslider("h:[1]Path/[1]Orbit Rate [unit:Hz]", 0.25, 0.01, 5, 0.01);
sweepX   = hslider("h:[1]Path/[2]Sweep X", 0.5, -1, 1, 0.01) : si.smoo;
sweepY   = hslider("h:[1]Path/[3]Sweep Y", 0.5, -1, 1, 0.01) : si.smoo;
sweepT   = hslider("h:[1]Path/[4]Sweep Time [unit:s]", 2, 0.05, 10, 0.01);
release  = hslider("h:[1]Path/[5]Release [unit:s]", 0.5, 0.01, 6, 0.01);

// the four corner sources
srcA = os.triangle(freq);
srcB = 0.5 * (os.sawtooth(freq * 0.997) + os.sawtooth(freq * 1.003));
srcC = 0.6 * os.square(freq * 2);
srcD = sy.fm((freq, freq * 3.5), (freq * 3.5 * 1.2));

// the path: joystick + orbit + envelope sweep (reached after sweepT)
sweep = en.asr(sweepT, 1, release, gate);
x = joyX + orbit * os.oscp(orbitHz, 0) + sweepX * sweep : max(0) : min(1);
y = joyY + orbit * os.oscp(orbitHz, ma.PI / 2) + sweepY * sweep : max(0) : min(1);

vector = (1 - x) * (1 - y) * srcA + x * (1 - y) * srcB
       + (1 - x) * y * srcC + x * y * srcD;

process = vector * en.adsr(0.02, 0.3, 0.85, release, gate) * gain * 0.25;
