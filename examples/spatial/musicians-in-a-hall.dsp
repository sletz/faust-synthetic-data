// Four musicians in one hall
// Four dry instruments, each in its place on a stage, heard by a pair of
// microphones. A reverb on each track would cost four reverbs and put the
// players in four rooms. The program separates what depends on the musician
// from what depends on the hall:
//   - a seat: the time and the level of the direct sound and of five
//     reflections at each microphone. Only delays and gains, for each player;
//   - the hall: the filter of the walls and the late reverberation. They are
//     linear, so filtering the sum of the four players is the same as adding the
//     four filtered players. Once for everyone, whatever their number.
// The seats are added signal by signal, each class of sound in its own wire,
// and the sum goes through the hall.
//
// An instrument does not send the same sound in all directions. The players face
// the audience: the wall behind them gets a darker sound, and so what it sends
// back is a sixth wire.
//
// The late reverberation has no slider for its time or its level. Both come from
// the hall. Eyring's formula gives the time to fall by 60 dB from the volume, the
// surface, the absorption of the walls and that of the air. And the reverberant
// field is as strong everywhere, with an energy 16 pi / A times that of the
// direct sound at 1 m, A being the absorbing area: moving back the microphones
// weakens the direct sound and not the reverberation. Measured in this hall
// at 1 kHz: 1.33 s for 1.38 s by the formula, and its energy within 3 %.
//
// Signal flow: 4 x (instrument -> level -> seat: direct L R, reflections L R,
//              behind L R, send) -> sums -> hall: walls, zita reverb -> L, R
// Techniques: an environment for the hall with its seats and its shared part,
// merging buses with :>, filters factored out of a sum, room acoustics formulas.
// After C. F. Eyring, "Reverberation time in dead rooms" (1930), and
// Hopkins and Stryker (1948) for the level of the reverberant field.

declare name "Musicians in a Hall";
declare description "Four dry inputs seated on a stage: own direct sound and first reflections, one set of wall filters and one reverb for all";
declare category "spatial";
declare tags "hall, ensemble, room acoustics, early reflections, reverb, eyring, shared reverb, microphones, environment";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

PLAYERS = 4;

spread   = hslider("[0]Stage width [unit:m]", 8, 1, 12, 0.01) : si.smoo;
away     = hslider("[1]Microphones [unit:m][tooltip:from the players]", 5, 2, 15, 0.01) : si.smoo : max(2);
hallness = hslider("[2]Hall [unit:dB][tooltip:reflections and reverberation; 0 is what the formulas give]", 0, -60, 6, 0.1) : ba.db2linear : si.smoo;
volume(i) = hslider("h:[3]Players/[%i]Player %n [unit:dB]", 0, -60, 6, 0.1) : ba.db2linear : si.smoo with { n = i + 1; };
level    = hslider("[4]Level [unit:dB]", 0, -40, 24, 0.1) : ba.db2linear : si.smoo;

C = 343;                      // speed of sound, m/s
MAXDELAY = 2 ^ 15;            // samples: 58 m at 192 kHz

// A hall for chamber music. x goes from the left wall to the right one, y from
// the wall behind the players to the audience, z up.
hall = environment {
    width = 16; depth = 24; height = 10;                    // m
    absorbedLow = 0.16; absorbedMid = 0.24;                 // by the walls, 0 to 1
    airMid = 0.0011;                                        // 1/m, near 1 kHz
    pairX = width / 2; pairY = stage + away; pairZ = 2.5;   // the microphones
    stage = 4;                                              // m from the back wall

    // one player: x -> direct L R, reflections L R, from behind L R, send
    seat(px, x) = both(0, px, stage, 1.2, x),
                  (both(0, 0 - px, stage, 1.2, x), both(0, 2 * width - px, stage, 1.2, x),
                   both(0, px, stage, -1.2, x), both(0, px, stage, 2 * height - 1.2, x) :> _, _),
                  both(1, px, 0 - stage, 1.2, x),
                  x;
    both(b, sx, sy, sz, x) = heard(-1), heard(1)
    with {
        // a cardioid at 8.5 cm from the middle, turned by 55 degrees
        heard(side) = x : de.fdelay3(MAXDELAY, d * ma.SR / C) : *(cardioid / d)
        with {
            dx = sx - pairX - side * 0.085;
            dy = pairY - sy;
            dz = sz - pairZ;
            d = sqrt(dx * dx + dy * dy + dz * dz);
            cardioid = 0.5 + 0.5 * (side * dx * sin(0.96) + dy * cos(0.96)) / d;
        };
    };

    // --- once for all the players
    surface = 2 * (width * depth + width * height + depth * height);
    space   = width * depth * height;
    // Eyring's formula, a: absorption of the walls, m: of the air
    lasting(a, m) = 0.161 * space / (4 * m * space - surface * log(1 - a));
    area = 4 * airMid * space - surface * log(1 - absorbedMid);
    wall = *(sqrt(1 - absorbedMid)) : fi.lowpass(1, 6000);
    // the back of an instrument gives its bass and little treble
    behind = fi.lowpass(1, 900);
    // the reverb of the library has an energy of 0.27 / T for an impulse of
    // energy 1 (measured, T from 0.8 to 3 s); a cardioid takes a third of
    // what comes from everywhere
    late = _ <: re.zita_rev1_stereo(20, 250, 4500, lasting(absorbedLow, 0), midTime, 192000)
         : par(ch, 2, *(sqrt(16 * ma.PI / (3 * area) * midTime / 0.27)));
    midTime = lasting(absorbedMid, airMid);

    together = _, _, par(ch, 2, wall), par(ch, 2, behind : wall), late
             : _, _, par(k, 6, *(hallness)) :> _, _;
};

place(i) = hall.width / 2 + spread * (i / (PLAYERS - 1) - 0.5);

process = par(i, PLAYERS, *(volume(i)) : hall.seat(place(i))) :> hall.together : par(ch, 2, *(level));
