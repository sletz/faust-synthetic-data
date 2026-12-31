// Stereo microphone arrays
// The same source heard by seven ways of placing microphones, as a sound
// engineer would compare them. A stereo recording tells where a sound comes from
// by two differences between its channels: one of level, one of time.
// Directional microphones at the same point give the first (X/Y, Blumlein,
// mid-side), omnidirectional ones apart give the second (A/B), and the arrays
// of the French and Dutch radios mix both (ORTF, NOS). The Decca tree adds
// a third microphone, in the middle and ahead, that fills the centre.
//
// A microphone is four numbers and two gains: its place, the direction where it
// looks, its pattern p, and what it gives to the left and to the right channel.
// It hears a source, at the distance d and at the angle a from its axis, with
// the gain (p + (1 - p) * cos(a)) / d and the delay d / c. p = 1 is an omni,
// 0.5 a cardioid, 0 a figure of eight, whose back is a negative side. The
// formula is the same for all, so an array is a list of microphones and
// nothing else.
//
// Three capsules are computed whatever the array, and the menu chooses their
// numbers: changing the array does not switch between seven circuits, it moves
// microphones. The numbers glide in 30 ms, so the change does not click.
//
// Signal flow: mono source -> 3 capsules (delay, distance, pattern) -> gains
//              to left and right -> sum
// Techniques: an environment for each array, with functions of the capsule as
// its fields, ba.selectn over the fields of seven environments,
// de.fdelay3 for distances, polar to rectangular geometry.
// After Blumlein (1931) and M. Williams, "The stereophonic zoom" (1984).

declare name "Stereo Microphone Arrays";
declare description "A mono source heard by seven stereo microphone arrays: A/B, X/Y, ORTF, NOS, Blumlein, Decca tree and mid-side";
declare category "spatial";
declare tags "microphone, stereo, ortf, blumlein, decca tree, mid-side, cardioid, recording, time difference, level difference";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

angle    = hslider("[0]Source angle [unit:deg][tooltip:0 ahead, positive to the right]", 30, -90, 90, 0.1) : si.smoo;
distance = hslider("[1]Source distance [unit:m]", 3, 1, 10, 0.01) : si.smoo : max(1);
array    = nentry("[2]Array [style:menu{'A/B':0;'X/Y':1;'ORTF':2;'NOS':3;'Blumlein':4;'Decca tree':5;'Mid-side':6}]", 2, 0, 6, 1);
sideGain = hslider("[3]Side level [tooltip:of the mid-side array]", 1, 0, 2, 0.01);
level    = hslider("[4]Level [unit:dB]", 0, -40, 12, 0.1) : ba.db2linear : si.smoo;

C = 343;              // speed of sound, m/s
MAXDELAY = 8192;      // 12 m at 192 kHz is 6717 samples

// --- the arrays. x(m) is the place of the capsule m, in metres to the right,
// y(m) ahead; look(m) its direction in degrees; toL and toR its two gains.
// Capsules 0 and 1 are a symmetric pair, the capsule 2 is silent in most arrays.
pair = environment {
    apart = 0;                               // m, between the two capsules
    open = 0;                                // degrees, between their axes
    shape = 0.5;                             // of the pattern: 1 omni, 0 figure of eight
    pattern(m) = shape;
    side(m) = ba.take(m + 1, (-1, 1, 0));    // left, right, middle
    x(m) = side(m) * apart / 2;
    y(m) = 0;
    look(m) = side(m) * open / 2;
    toL(m) = m == 0;
    toR(m) = m == 1;
};

ab       = pair[apart = 0.5; shape = 1;];
xy       = pair[open = 90;];
ortf     = pair[apart = 0.17; open = 110;];
nos      = pair[apart = 0.3; open = 90;];
blumlein = pair[open = 90; shape = 0;];
decca    = pair[apart = 2; shape = 1;
                y(m) = m == 2;               // the third microphone, 1 m ahead
                toL(m) = ba.take(m + 1, (1, 0, 0.5));
                toR(m) = ba.take(m + 1, (0, 1, 0.5));];
// a cardioid that looks ahead and a figure of eight that looks to the left:
// their sum is the left channel, their difference the right one
midSide  = pair[pattern(m) = ba.take(m + 1, (0.5, 0, 0));
                look(m) = ba.take(m + 1, (0, -90, 0));
                toL(m) = ba.take(m + 1, (0.7, sideGain * 0.7, 0));
                toR(m) = ba.take(m + 1, (0.7, 0 - sideGain * 0.7, 0));];

// the number `get` of the array that the menu shows; `get` is a function of an
// environment, so that one definition reads any field of the seven
chosen(get) = par(k, 7, get(ba.take(k + 1, (ab, xy, ortf, nos, blumlein, decca, midSide))))
            : ba.selectn(7, int(array)) : si.smooth(ba.tau2pole(0.03));

// --- one capsule and its two gains
sourceX = distance * sin(angle * ma.PI / 180);
sourceY = distance * cos(angle * ma.PI / 180);

capsule(m) = de.fdelay3(MAXDELAY, d * ma.SR / C) : *(gain) <: *(toL), *(toR)
with {
    dx = sourceX - chosen(\(A).(A.x(m)));
    dy = sourceY - chosen(\(A).(A.y(m)));
    d = sqrt(dx * dx + dy * dy) : max(0.1);
    look = chosen(\(A).(A.look(m))) * ma.PI / 180;
    cosine = (dx * sin(look) + dy * cos(look)) / d;
    pattern = chosen(\(A).(A.pattern(m)));
    gain = (pattern + (1 - pattern) * cosine) / d;
    toL = chosen(\(A).(A.toL(m)));
    toR = chosen(\(A).(A.toR(m)));
};

process = _ <: par(m, 3, capsule(m)) :> *(level), *(level);
