// Strummed Karplus-Strong chords
// Six pm.ks strings strummed like a guitar or an autoharp, playing a looping
// I - vi - IV - V progression: one strum per beat, down on the beat and up on
// the off-beat (or always down), the strings fired one after another a few
// milliseconds apart. The chord changes every bar.
//
// Pitches are piano key numbers converted by ba.pianokey2hz (key 49 = A440):
// key of string i = base key + root of the current chord + the string's
// interval in the chord's voicing. The voicings, a six-string major and minor
// shape (root, fifth, octave, third, fifth, double octave), are tuples given by
// pattern matching on the chord quality, and ba.selector takes the i-th
// interval at compile time. Each string latches its new interval when it is
// plucked, so a ringing string never changes pitch.
//
// Timing is counted in samples: ba.pulse marks each beat, ba.period numbers
// the beats of the 4-bar loop, and ba.countup measures the time since the
// beat, so string i fires on the sample where that count reaches its slot.
//
// Signal flow: tempo -> beat clock, beat number, samples since the beat
//              -> 6 x (strum slot -> trigger -> latched key -> ba.pianokey2hz
//              -> impulse through a low-pass -> pm.ks) -> stereo spread
// Techniques: case { } returning tuples, ba.selector and ba.selectn,
// ba.pulse, ba.period, ba.countup, ba.latch, ba.pianokey2hz, pm.ks with
// pm.f2l, par over the strings.

declare name "Strummed KS Chords";
declare description "Six pm.ks strings strumming a looping I-vi-IV-V progression, pitched with piano key numbers";
declare category "physical-models/strings";
declare tags "karplus-strong, strum, chords, pm.ks, piano key, pattern matching, guitar, autoharp";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tempo   = hslider("[0]Tempo [unit:BPM]", 96, 40, 200, 0.1);
baseKey = nentry("[1]Base Key [tooltip:piano key number, 28 = C3, 40 = middle C]", 28, 23, 40, 1);
strumMs = hslider("[2]Strum Time [unit:ms]", 45, 5, 120, 1);
upDown  = checkbox("[3]Alternate Up and Down");
damping = hslider("[4]Damping", 0.04, 0.005, 0.3, 0.001);
level   = hslider("[5]Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;

// six-string voicings in semitones above the chord root
voicing = case {
    (0) => (0, 7, 12, 16, 19, 24);   // major
    (1) => (0, 7, 12, 15, 19, 24);   // minor
};

// the progression, one chord per bar: root in semitones, quality
roots     = (0, 9, 5, 7);            // I, vi, IV, V
qualities = (0, 1, 0, 0);

// time, in whole samples
P = int(ma.SR * 60 / tempo);                 // one beat
beatClock = ba.pulse(P);
beatNum   = int(ba.period(16 * P) / P);      // 0..15 over the 4-bar loop
since     = ba.countup(P, beatClock);        // samples since the beat
chord     = int(beatNum / 4);
goingUp   = upDown * (beatNum % 2);          // up-strum on the off-beats

// string i's slot in the strum: low to high going down, high to low going up
slotLen = int(strumMs * 0.001 * ma.SR / 5);
trigger(i) = since == slotLen * select2(goingUp, i, 5 - i);

// the interval of string i in the current chord, latched at its pluck
interval(i) = root + select2(minor, voicing(0) : ba.selector(i, 6), voicing(1) : ba.selector(i, 6))
with {
    root  = roots : ba.selectn(4, chord);
    minor = qualities : ba.selectn(4, chord);
};

string(i) = pm.ks(pm.f2l(f), damping, pluck) : fi.dcblocker   // the pluck has a DC part
with {
    key   = baseKey + (interval(i) : ba.latch(trigger(i)));
    f     = ba.pianokey2hz(key);
    vel   = select2(goingUp, 1, 0.7) * (1 - 0.05 * i);     // up-strums are lighter
    pluck = trigger(i) * vel : fi.lowpass(1, 2500);       // a softened impulse
};

// strings spread from left (low) to right (high)
spreadOut(i) = _ <: *(sqrt(1 - p)), *(sqrt(p)) with { p = 0.2 + 0.12 * i; };

process = par(i, 6, string(i) : spreadOut(i)) :> *(level), *(level);
