// Tonewheel organ with one set of wheels for all the keys
// In a tonewheel organ the keys make no sound: sixty wheels turn all the time
// on one motor, and a key only closes nine switches, one per drawbar, that
// connect nine of the wheels to the output. Two notes that need the same wheel
// get the same wave, with the same phase: an octave does not beat, and the
// organ does not sound like several copies of a voice.
//
// This is a program for the whole keyboard, without [nvoices:N]. It writes, for
// each of the 13 keys and each of the 9 drawbars, `contact * wheel(n)`: 117
// products. But wheel(24) written in five places is one expression, and Faust
// computes identical expressions once: the generated code has 61 oscillators,
// one per wheel that some key can reach. Sharing is a matter of writing the
// same thing.
//
// The nine switches of a key do not close together. The key takes a few
// milliseconds to go down, and each switch closes at its own height: this is
// the click of the organ, and nothing is added to imitate it. The wheels are
// geared to the motor with whole numbers of teeth, so the scale is not quite
// the tempered one (the ratios are those published for the instrument).
//
// The chords are whole numbers whose bits are the keys that are down: 145 is
// 10010001 in base two, the keys 0, 4 and 7, a major chord.
//
// Signal flow: 61 wheels -> 13 x 9 switches * drawbars -> sum -> soft limit
// Techniques: common subexpressions as a shared bank of oscillators, sum over
// two indices, bits read with >> and &, a moving key as a ramp compared with
// nine thresholds, wheel frequencies from two lists of teeth.

declare name "Shared Tonewheels";
declare description "Thirteen-key organ whose keys close nine contacts each on one shared bank of free-running wheels";
declare category "synthesizers/additive-and-organ";
declare tags "organ, tonewheel, drawbar, key click, shared oscillators, common subexpression, bitmask, gears";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

chord  = nentry("[0]Chord [style:menu{'Off':0;'Major':145;'Minor':137;'Fourths':1057;'Octave':4097}]", 145, 0, 8191, 1);
bar(d) = vslider("h:[1]Drawbars/[%d]Bar %n", ba.take(d + 1, registration), 0, 8, 1) : gainOf : si.smoo
with { n = d + 1; };
travel = hslider("[3]Key travel [unit:ms][tooltip:slow keys spread the contacts]", 6, 0.5, 40, 0.1) / 1000;
level  = hslider("[4]Level [unit:dB]", -18, -40, 0, 0.1) : ba.db2linear : si.smoo;

registration = (8, 8, 8, 0, 0, 0, 0, 0, 4);
gainOf(x) = ba.if(x > 0, ba.db2linear(3 * (x - 8)), 0);     // 3 dB per step, 0 is off

// --- the wheels: two gears for each note of the scale, twice as many teeth
// on the wheel for each octave, a motor of 20 turns per second
driving = (85, 71, 67, 105, 103, 84, 74, 98, 96, 88, 67, 108);
driven  = (104, 82, 73, 108, 100, 77, 64, 80, 74, 64, 46, 70);
wheel(n) = os.osc(20 * ba.take(note + 1, driving) / ba.take(note + 1, driven) * 2 ^ (octave + 1))
with {
    note   = n % 12;
    octave = int(n / 12);
};

// --- the keys: 0 is up, 1 is down, `travel` seconds between the two
KEYS = 13;
key(k) = down : ramp
with {
    down = max((int(chord) >> k) & 1, checkbox("h:[2]Keys/[%2k]%2k [midi:key %m]")) with { m = 60 + k; };
    ramp(target) = moved ~ _
    with { moved(p) = p + max(0 - speed, min(speed, target - p)); };
    speed = 1 / max(1, travel * ma.SR);
};

// the switch of drawbar d under key k closes when the key passes its height,
// and takes a tenth of a millisecond to do so
contact(k, d) = key(k) > height : si.smooth(ba.tau2pole(0.0001))
with { height = 0.1 + 0.8 * ma.frac(0.618034 * (9 * k + d + 1)); };

// semitones from the key to the wheel of each drawbar, the lowest being 0:
// 16', 5 1/3', 8', 4', 2 2/3', 2', 1 3/5', 1 1/3', 1'
offsets = (0, 19, 12, 24, 31, 36, 40, 43, 48);

FIRST = 12;             // the 16' of the lowest key: C2, 65.4 Hz
organ = sum(k, KEYS, sum(d, 9, contact(k, d) * bar(d) * wheel(FIRST + k + ba.take(d + 1, offsets))));

process = organ * level : ma.tanh;
