// Tape hysteresis
// The saturation of a magnetic tape. A tape remembers: its magnetization lags
// behind the field of the head, and depends on where it comes from, so that a
// signal draws a loop instead of a curve. A loop colours quiet sounds as well:
// when the level falls by 20 dB, the third harmonic falls by 20 dB against the
// note, where a smooth waveshaper such as tanh would lose 40. The loop is
// that of Jiles and Atherton (1986), solved by the library with four steps per
// sample. The two filters after it are those of the playback head: a bump in the
// low frequencies, set by its size, and a loss at the top, set by its gap, both
// an octave higher when the tape runs twice as fast.
//
// Declared under the LGPL 2.1, the licence of hy.ja_processor.
//
// Signal flow: input -> drive -> hysteresis loop -> head bump -> gap loss
//              -> level, mixed with the input
// Techniques: hy.ja_processor and the physical meaning of its parameters,
// fi.peak_eq and fi.lowpass for the head, settings of the head deduced from one
// tape speed, one mono channel used by par.
//
// Reference: D. C. Jiles and D. L. Atherton, "Theory of ferromagnetic
// hysteresis", Journal of Magnetism and Magnetic Materials 61, 1986.

declare name "Tape Hysteresis";
declare description "Magnetic tape saturation with a Jiles-Atherton hysteresis loop, head bump and gap loss";
declare category "effects/distortion";
declare tags "tape, hysteresis, jiles-atherton, saturation, magnetic, head bump, warmth";
declare author "faust-synthetic-data";
declare license "LGPL-2.1-only";
declare version "1.0";

import("stdfaust.lib");

drive   = hslider("h:[0]Tape/[0]Drive [unit:dB]", 45, 0, 60, 0.1) : si.smoo : ba.db2linear;
loop    = hslider("h:[0]Tape/[1]Loop Width [tooltip:coercivity, how strongly the tape resists a change]", 380, 250, 1000, 1)
        : si.smoo : max(250);
soft    = hslider("h:[0]Tape/[2]Softness [tooltip:a gentle curve or a sudden one]", 720, 300, 1500, 1) : si.smoo : max(300);
tape    = nentry("h:[1]Head/[0]Tape Speed [style:menu{'7.5 ips':0;'15 ips':1;'30 ips':2}]", 1, 0, 2, 1);
bump    = hslider("h:[1]Head/[1]Bump [unit:dB]", 3, 0, 9, 0.1) : si.smoo;
level   = hslider("h:[2]Output/[0]Level [unit:dB]", -2, -30, 12, 0.1) : ba.db2linear : si.smoo;
mix     = hslider("h:[2]Output/[1]Mix", 1, 0, 1, 0.01) : si.smoo;

// how much the tape can hold, and how much of its movement is reversible
saturation = 380;
reversible = 0.25;
coupling   = 0.015;

magnetize = hy.ja_processor(saturation, soft, coupling, loop, reversible, drive, 1);

// twice the speed: the bump is an octave higher, the loss begins an octave higher
head = fi.peak_eq(bump, bumpFreq, bumpFreq) : fi.lowpass(1, min(lossFreq, 0.45 * ma.SR))
with {
    twice    = 2 ^ tape : si.smoo : max(1);
    bumpFreq = 40 * twice;
    lossFreq = 7000 * twice;
};

channel = _ <: _, (magnetize : head : *(level)) : si.interpolate(mix);

process = par(c, 2, channel);
