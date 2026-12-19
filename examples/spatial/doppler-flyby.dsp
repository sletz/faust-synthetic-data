// Doppler fly-by
// A sound source travels back and forth along a straight road that passes
// in front of the listener. Three things change with its distance r:
//   - the propagation delay r / c: while the distance shrinks the delay line
//     is read faster than it is written and the pitch rises, while it grows
//     the pitch falls. This is the Doppler effect, with no pitch shifter;
//   - the level, which falls as 1/r (inverse distance law), from a
//     reference distance of 1 m;
//   - the brightness: air absorbs the high frequencies over distance, here
//     approximated by a low-pass whose cutoff falls as the source recedes.
// The position on the road also sets a constant-power stereo position, from
// the angle under which the listener sees the source.
//
// Signal flow: input -> variable delay (r / c) -> 1/r gain -> air low-pass
//              -> constant-power pan -> L, R
// Techniques: de.fdelay read with a smoothly changing delay, a triangle LFO
// (os.lf_triangle) as the trajectory so that the position never jumps,
// fi.lowpass for the air, atan2 for the direction, hbargraphs for the
// distance and the instantaneous pitch ratio. The source turns round at the
// ends of the road, far away, where its pitch jumps from low to high.

declare name "Doppler Fly-by";
declare description "Moving source with Doppler shift, distance attenuation, air absorption and panning";
declare category "spatial";
declare tags "doppler, distance, moving source, air absorption, panning, delay";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

speed   = hslider("[0]Speed [unit:m/s]", 20, 1, 80, 0.1) : si.smoo;
road    = hslider("[1]Road length [unit:m]", 120, 20, 200, 1);
lateral = hslider("[2]Distance to the road [unit:m]", 4, 1, 30, 0.1) : si.smoo;
air     = hslider("[3]Air absorption", 1, 0, 4, 0.01);
level   = hslider("[4]Level [unit:dB]", 6, -40, 12, 0.1) : ba.db2linear : si.smoo;

c = 343;  // speed of sound in m/s

// position along the road, from -road/2 to road/2 and back: a triangle
// whose period is the time of a round trip
x = road / 2 * os.lf_triangle(speed / (2 * road));

r = sqrt(x * x + lateral * lateral);     // distance to the listener

maxDelay = 65536;   // samples: 150 m of air at 96 kHz
delaySamples = r / c * ma.SR;

attenuation = 1 / max(1, r);
airCutoff = 20000 / (1 + air * r / 20) : min(0.45 * ma.SR);

// angle seen from the listener, -90 (left) to 90 degrees (right), mapped to
// a constant-power pan
direction = atan2(x, lateral);
p = (sin(direction) + 1) / 2;
panL = cos(p * ma.PI / 2);
panR = sin(p * ma.PI / 2);

// pitch ratio heard: 1 - d(delay)/dt, shown for reference
ratio = 1 - (delaySamples - delaySamples') : hbargraph("[6]Pitch ratio", 0.7, 1.3);
dist  = r : hbargraph("[5]Distance [unit:m]", 0, 110);

source = *(level) : de.fdelay(maxDelay, delaySamples) : *(attenuation)
       : fi.lowpass(2, airCutoff) : attach(_, dist) : attach(_, ratio);

process = source <: *(panL), *(panR);
