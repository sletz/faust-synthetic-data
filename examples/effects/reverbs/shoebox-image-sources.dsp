// Image sources of a rectangular room
// The first reflections of a room, computed from its geometry instead of read in
// a table of delays (as in early-reflections.dsp). A wall is a mirror for the
// sound: what it sends back seems to come from an image of the source behind
// it. Two walls that face each other make an endless row of images, and
// the six surfaces of a box a grid of them in three directions. Each image is
// heard as a source of its own: later by distance / c, weaker by 1 / distance,
// from its own direction.
//
// Along one axis, for a room of length S and a source at x, the image number m
// is at m S + x if m is even, at (m + 1) S - x if it is odd, and its sound has
// met |m| walls. The images that met two walls at most, |i| + |j| + |k| <= 2, are
// the source itself, 6 of the first order and 18 of the second. The program
// writes the whole grid of 5 x 5 x 5, and a pattern matched at compile time on
// the number of walls removes the 100 others: they cost nothing.
//
// A pair of directional microphones listens. They differ by the time
// and by the level of each image, which gives the reflections a place around the
// listener. Moving the source or the microphones moves all the images, with
// the right Doppler effect.
//
// The walls absorb the treble more than the bass. This filter depends on the
// number of walls only, not on the image: written in each of the 50 paths, it is
// computed twice, for one and for two walls, because the compiler
// computes identical expressions once.
//
// Signal flow: (L + R) / 2 -> 0, 1 or 2 walls -> 25 delays, distances and
//              directions for each microphone -> sum (the direct sound is image 0 0 0)
// Techniques: image sources by pattern matching on a constant condition, sum
// over three indices, shared filters by common subexpressions, de.fdelay.
// After Allen and Berkley, "Image method for efficiently simulating small-room
// acoustics" (1979).

declare name "Shoebox Image Sources";
declare description "Direct sound and reflections up to the second order of a rectangular room, by image sources and two microphones";
declare category "effects/reverbs";
declare tags "early reflections, image source, room acoustics, geometry, microphones, doppler, pattern matching, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

roomGroup(x)   = hgroup("[0]Room", x);
placesGroup(x) = hgroup("[1]Places", x);

slow = si.smooth(ba.tau2pole(0.15));        // what moves in a room does not jump
W = roomGroup(vslider("[0]Width [unit:m]", 7, 3, 20, 0.01)) : slow : max(3);
D = roomGroup(vslider("[1]Depth [unit:m]", 10, 3, 30, 0.01)) : slow : max(3);
H = roomGroup(vslider("[2]Height [unit:m]", 3.5, 2.2, 12, 0.01)) : slow : max(2.2);
absorption = roomGroup(vslider("[3]Absorption", 0.25, 0.01, 1, 0.01)) : si.smoo;
treble     = roomGroup(vslider("[4]Walls [unit:Hz][scale:log][tooltip:they absorb more above this]", 5000, 500, 16000, 1)) : si.smoo;

// from the left wall and from the front wall, as a part of the room
sourceX = placesGroup(vslider("[0]Source X", 0.35, 0.05, 0.95, 0.001)) * W : slow;
sourceY = placesGroup(vslider("[1]Source Y", 0.2, 0.05, 0.95, 0.001)) * D : slow;
micX    = placesGroup(vslider("[2]Microphones X", 0.5, 0.05, 0.95, 0.001)) * W : slow;
micY    = placesGroup(vslider("[3]Microphones Y", 0.6, 0.05, 0.95, 0.001)) * D : slow;
sourceZ = 1.5;                    // m above the floor
micZ    = 1.7;

direct = hslider("[2]Direct [unit:dB]", 0, -60, 12, 0.1) : ba.db2linear : si.smoo;
early  = hslider("[3]Reflections [unit:dB]", 0, -60, 12, 0.1) : ba.db2linear : si.smoo;

ORDER = 2;                        // most walls that an image has met
C = 343;                          // speed of sound, m/s
MAXDELAY = 2 ^ 16;                // samples: 117 m at 192 kHz

// what a sound keeps after n walls
walls(n) = seq(i, n, *(sqrt(1 - absorption)) : fi.lowpass(1, treble));

// the image m of a source at x between two walls at 0 and at S
image(m, S, x) = ba.if(m % 2 == 0, m * S + x, (m + 1) * S - x);

// The path from the image (i, j, k) to a microphone at (mx, my), that looks at
// the angle `look` from the front wall: a cardioid. The first argument says at compile
// time whether the image has met too many walls.
path(1, i, j, k, mx, my, look) = !, 0;
path(0, i, j, k, mx, my, look) = walls(order) : de.fdelay(MAXDELAY, d * ma.SR / C) : *(gain)
with {
    order = abs(i) + abs(j) + abs(k);
    dx = image(i, W, sourceX) - mx;
    dy = my - image(j, D, sourceY);              // positive ahead of the microphones
    dz = image(k, H, sourceZ) - micZ;
    d = sqrt(dx * dx + dy * dy + dz * dz) : max(0.3);
    cardioid = 0.5 + 0.5 * (dx * sin(look) + dy * cos(look)) / d;
    gain = cardioid / d * select2(order > 0, direct, early);
};

GRID = 2 * ORDER + 1;
microphone(mx, my, look) = _ <: par(i, GRID, par(j, GRID, par(k, GRID, one(i - ORDER, j - ORDER, k - ORDER)))) :> _
with { one(i, j, k) = path(abs(i) + abs(j) + abs(k) > ORDER, i, j, k, mx, my, look); };

// an ORTF pair: 17 cm and 110 degrees between the two
process = + : *(0.5) <: microphone(micX - 0.085, micY, -0.96), microphone(micX + 0.085, micY, 0.96);
