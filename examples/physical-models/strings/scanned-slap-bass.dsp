// Slap bass, the string computed point by point
// The equation of a stiff string, solved on a grid of up to 200 points that hits a
// fingerboard. A delay line cannot do it: the string touches the frets at places and
// times that nobody knows in advance, and each contact sends new waves both ways.
//
// Written with par, the grid would have a fixed number of points and thousands of
// operations in the code. Here one point is written. ondemand(points) runs it
// `points` times in a sample, and the output of the block is the grid read point after
// point, along the string, then along the string one step later. So the past
// values are neighbours: @(points) is the same place one step earlier,
// @(points - 1) and @(points + 1) are the places on its two sides, and @(2 * points) is
// two steps earlier. A lower note has more points, as a longer string must.
//
// Techniques of the block:
// - it runs near 24 kHz (one sample in two at 44.1 and 48 kHz): the clock is 0 on the other
//   samples, half a second after the end of the note, when the string is quiet, and
//   after 40 seconds of a note that is held;
// - what remembers something at the rate of the samples (the note that is held, the age
//   of the note) is computed outside and comes in as an argument. A definition of
//   the program named inside would be computed again there, in the time of the block;
// - a new note changes the length of the lines: for three steps the grid is not
//   computed but filled, with the shape that the finger gives, then let go.
//
// The fingerboard is max(board, string): the string stops where it lands. This takes
// energy away and never gives any, and the scheme stays stable. The partials are within
// 4 cents of the theory up to the twelfth, for E1 and G2, and a separate program that
// computes the whole grid at each step gives the same string to 1e-12 mm.
//
// Signal flow: note -> number of points, shape at the start -> string under ondemand
//              -> speed over the pickup -> tone -> output
// ondemand is a primitive of faust-rs: this program does not compile with faust.
// After S. Bilbao, "Numerical Sound Synthesis" (2009), for the scheme and its
// stability, and Rank and Kubin, "A waveguide model for slapbass synthesis"
// (1997), for the contact seen as a limit on the position.

declare name "Scanned Slap Bass";
declare description "Stiff bass string by finite differences, one point per turn of ondemand, hitting the frets of the neck";
declare category "physical-models/strings";
declare tags "bass, slap, string, finite differences, collision, frets, ondemand, physical model, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare compiler "faust-rs";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 41.2, 41.2, 400, 0.01);
gain = hslider("gain", 0.8, 0, 1, 0.01);
gate = button("gate");

attack = nentry("[0]Attack [style:menu{'Finger':0;'Pop':1;'Thumb':2}]", 2, 0, 2, 1);
neck   = nentry("[1]Neck [style:menu{'Frets':0;'Fretless':1}]", 0, 0, 1, 1);
action = hslider("[2]Action [unit:mm][tooltip:height of the string over the middle of its length]", 1.5, 0.2, 8, 0.01);
tone   = hslider("[3]Tone [unit:Hz][scale:log]", 4000, 200, 10000, 1) : si.smoo;
level  = hslider("[4]Level [unit:dB]", -6, -40, 12, 0.1) : ba.db2linear : si.smoo;

// --- the bass, in metres, millimetres for the displacement
SCALE  = 0.864;
BRIDGE = SCALE / 4;                 // from the bridge to the last of the 24 frets
STIFFNESS = 0.0001;                 // partial n is at n * f * sqrt(1 + STIFFNESS * n^2)
RINGING = 0.5;                      // 1/s, losses of all the partials
FRICTION = 0.0003;                  // m2/s, losses that grow with frequency

// --- the time of the string
EVERY = int(ma.SR / 24000 + 0.5);   // samples in one step
STEP  = EVERY / ma.SR;
tick  = (ba.time % EVERY) == 0;
start = (gate > gate') | ((gate > 0) & (freq != freq'));    // a slurred note is played again
f     = (ba.if(start, freq, _) ~ _) : max(41);              // held with the note
age   = (\(a).(ba.if(start, 0, a + tick'))) ~ _;            // steps since its start
flip  = (\(x).(ba.if(tick, 1 - x, x))) ~ _;                 // changes at each step
sounding = ((gate > 0) | (idle < 0.5 * ma.SR)) & (age * STEP < 40)
with { idle = (+(1) : *(gate == 0)) ~ _; };

// --- the string: E, A, D or G, stopped at the fret of the note
nut     = ba.if(f < 54.5, 41.2, ba.if(f < 72.8, 55, ba.if(f < 97.2, 73.42, 98)));
length  = SCALE * nut / f;
// the largest number of cells for which the scheme is stable: with
// c = (2 f STEP cells)^2, c * (1 + 4 STIFFNESS cells^2 / PI^2) must stay under 1
MOST    = 400;
cells   = min(MOST, int(0.97 * sqrt((sqrt(1 + 16 * STIFFNESS / (ma.PI * 2 * f * STEP) ^ 2) - 1)
                                    * ma.PI ^ 2 / (8 * STIFFNESS))));
courant = (2 * f * STEP * cells) ^ 2;
stiff   = STIFFNESS * courant * cells ^ 2 / ma.PI ^ 2;
rub     = 2 * FRICTION * STEP * (cells / length) ^ 2;
drag    = STEP * ba.if(gate, RINGING, 40);                  // a finger mutes the string

// one point: its position, and the position of the point over the pickup
point(flip, age, cells, length, courant, stiff, rub, drag) = along ~ (_, _) : !, _
with {
    along(last, heard) = u, ba.if(i == int(cells * (1 - 0.15 / length)), u, heard)
    with {
        i  = (\(n).(ba.if(flip != flip', 0, n + 1))) ~ _;   // from the finger to the bridge
        at(steps, side) = last @ max(0, min(2 * MOST + 4, steps * (cells + 1) - side - 1));
        curve(steps) = at(steps, 1) + at(steps, -1) - 2 * at(steps, 0);
        curve4 = ba.if((i > 1) & (i < cells - 1),
                       at(1, 2) + at(1, -2) - 4 * (at(1, 1) + at(1, -1)) + 6 * at(1, 0), 0);
        free = (2 * at(1, 0) - (1 - drag) * at(2, 0) + courant * curve(1) - stiff * curve4
                + rub * (curve(1) - curve(2))) / (1 + drag);

        // the start: pulled to a corner and let go, or thrown at the last fret. The same
        // force pulls a short string less far
        x = i * length / cells;  toBridge = length - x;
        pulled = gain * ba.if(attack == 1, 7.5, 2) * (1 - 0.17 / length) * min(x / (length - 0.17), toBridge / 0.17);
        thrown = 0 - gain * 12000 * STEP * (age == 2) * exp(0 - ((toBridge - BRIDGE) / 0.012) ^ 2);
        begun = ba.if(attack == 2, thrown, pulled);

        // frets passed since the finger; the octave is not to fall just under 12
        fret(i) = int(12 * ma.log2(cells / max(1, cells - i)) + 0.000001);
        contact = (toBridge > BRIDGE) & ((neck == 1) | (fret(i) > fret(i - 1)));
        board = ba.if(contact, 0 - action * (0.2 + 1.6 * x / length), -1000);
        u = ba.if((i == 0) | (i == cells), 0, ba.if(age < 3, begun, max(board, free)));
    };
};

string = (tick * sounding * (cells + 1), flip, age, cells, length, courant, stiff, rub, drag)
       : ondemand(point);

// a magnetic pickup hears the speed; a line is drawn between two steps. Filling the grid is
// not a movement of the string: heard, it would be a click 25 times louder than the note
pickup = line((string - string @ EVERY) / STEP * (age > 2))
with { line(v) = v @ EVERY + (v - v @ EVERY) * ((ba.time % EVERY) + 1) / EVERY; };

// the gain leaves room for chords: four loud notes stay below 1
process = pickup / 5700 : fi.lowpass(2, tone) : *(level);
