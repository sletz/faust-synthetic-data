// Ambient drift
// A self-playing ambient patch. Four pad voices each follow their own slow
// clock, with periods that share no common multiple, so the chords they
// form keep changing and never repeat in the same order. At each tick a
// voice picks a random note of a minor pentatonic scale, swells in, holds
// and fades out. Every voice is a pair of detuned sawtooth waves under a
// low-pass filter that breathes with its own slow LFO; a long reverb blends
// them into one evolving texture.
//
// Signal flow: 4 voices: slow clock -> random degree (held) -> pitch
//              -> 2 detuned saws -> low-pass (LFO) -> * swell envelope -> pan
//              -> sum -> zita reverb -> dry/wet -> stereo
// Techniques: os.lf_imptrain clocks with incommensurate periods, ba.latch on
// no.noises, ba.selectn for the scale, a "hold" ramp written with ~ and max,
// en.asr swells, os.sawtooth, fi.lowpass moved by os.lf_triangle,
// sp.panner, re.zita_rev1_stereo.

declare name "Ambient Drift";
declare description "Self-playing ambient pad: four voices on independent slow clocks, random pentatonic notes, breathing filters and long reverb";
declare category "generative";
declare tags "ambient, generative, pad, self-playing, pentatonic, reverb, drone";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

pace    = hslider("[0]Pace", 1, 0.25, 4, 0.01);              // faster changes
root    = hslider("[1]Root [unit:midi]", 45, 30, 60, 1);
bright  = hslider("[2]Brightness [unit:Hz] [scale:log]", 900, 200, 5000, 1) : si.smoo;
detune  = hslider("[3]Detune [unit:cent]", 7, 0, 30, 0.1);
space   = hslider("[4]Space", 0.6, 0, 1, 0.01) : si.smoo;
level   = hslider("[5]Level", 0.8, 0, 1, 0.01) : si.smoo;

V = 4;
periods = (7.3, 9.1, 11.7, 13.9);     // seconds between notes, per voice
pans    = (0.2, 0.4, 0.6, 0.8);
octaves = (0, 1, 1, 2);               // register of each voice

cents2ratio(c) = pow(2, c / 1200);

voice(k) = (os.sawtooth(f * cents2ratio(detune)) + os.sawtooth(f / cents2ratio(detune))) * 0.5
         : fi.lowpass(2, cutoff) : *(swell) : sp.panner(ba.take(k + 1, pans))
with {
    period = ba.take(k + 1, periods) / pace;
    tick = os.lf_imptrain(1 / period) | (1 - 1');     // first note at once
    degree = (no.noises(V, k) * 0.5 + 0.5) * 5 : int : min(4) : ba.latch(tick);
    semis = (0, 3, 5, 7, 10) : ba.selectn(5, degree);
    f = ba.midikey2hz(root + 12 * ba.take(k + 1, octaves) + semis);
    // the note holds for 60% of the period, then fades out
    hold = (tick : max ~ (_ - 1 / (0.6 * period * ma.SR) : max(0))) > 0;
    swell = en.asr(0.3 * period, 1, 0.35 * period, hold);
    cutoff = bright * (1 + 0.6 * os.lf_triangle(0.05 + 0.013 * k));
};

pads = par(k, V, voice(k)) :> _, _;

// zita reverb: 60 ms pre-delay, 6 s low and 5 s mid decay times
reverb = re.zita_rev1_stereo(60, 200, 6000, 6, 5, 192000);

process = pads <: _, _, reverb : ro.interleave(2, 2)
        : par(c, 2, si.interpolate(space)) : par(c, 2, *(level) : ma.tanh);
