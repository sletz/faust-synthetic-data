// String machine
// A string ensemble in the style of the divide-down "string machines" of the
// 1970s: every key plays bright sawtooth waves in two registers (8' and 4',
// the note and its upper octave), with slow attack and release, a brightness
// filter, and then the whole keyboard goes through an ensemble chorus: three
// delay lines whose times are modulated by a slow and a fast LFO, with
// phases 120 degrees apart. The ensemble is what makes a few sawtooth waves
// sound like a section of strings.
//
// Signal flow: voice: saw 8' + saw 4' -> low-pass -> ASR envelope -> gain
//              effect: mono sum -> 3 modulated delays -> stereo matrix
// Techniques: os.sawtooth, fi.lowpass, en.asr for the voice; the ensemble is
// written from primitives: par(i, 3, ...) of de.fdelay lines whose delay is
// the sum of two sine LFOs (os.oscp with phase offsets 2*pi*i/3), mixed to
// left and right with different weights.

declare name "String Machine";
declare description "Divide-down style string ensemble: two-register saw voices into a three-line ensemble chorus";
declare category "synthesizers/subtractive";
declare tags "string machine, ensemble, chorus, strings, polyphonic, effect";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

level8   = hslider("h:[0]Strings/[0]8' Level", 0.8, 0, 1, 0.01) : si.smoo;
level4   = hslider("h:[0]Strings/[1]4' Level", 0.5, 0, 1, 0.01) : si.smoo;
bright   = hslider("h:[0]Strings/[2]Brightness [unit:Hz] [scale:log]", 3500, 500, 12000, 1) : si.smoo;
attack   = hslider("h:[0]Strings/[3]Attack [unit:s]", 0.3, 0.01, 4, 0.01);
release  = hslider("h:[0]Strings/[4]Release [unit:s]", 1, 0.05, 6, 0.01);
ensDepth = hslider("h:[1]Ensemble/[0]Depth", 0.7, 0, 1, 0.01) : si.smoo;
ensMix   = hslider("h:[1]Ensemble/[1]Mix", 0.8, 0, 1, 0.01) : si.smoo;

// one key: two registers of sawtooth waves
process = (level8 * os.sawtooth(freq) + level4 * os.sawtooth(2 * freq))
        : fi.lowpass(2, bright)
        : *(en.asr(attack, 1, release, gate) * gain * 0.15);

// ensemble: 3 delay lines modulated by a 0.6 Hz and a 6 Hz LFO
effect = _ <: (dry, dry), (par(i, 3, line(i)) : toStereo) : ro.interleave(2, 2) : mix, mix
with {
    dry = _;
    maxDelay = 2048;
    line(i) = de.fdelay(maxDelay, delayMs(i) * ma.SR / 1000);
    delayMs(i) = 5 + ensDepth * (1.5 * (1 + os.oscp(0.6, phase(i)))
                               + 0.25 * (1 + os.oscp(6.1, phase(i))))
    with { phase(i) = 2 * ma.PI * i / 3; };
    // line 0 left, line 2 right, line 1 in the center
    toStereo(a, b, c) = (a + 0.5 * b) * 0.6, (c + 0.5 * b) * 0.6;
    mix(d, w) = d * (1 - ensMix) + w * ensMix;
};
