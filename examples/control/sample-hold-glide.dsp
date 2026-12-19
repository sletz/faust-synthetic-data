// Sample and hold melody with slew limiter (portamento)
// A random melody generator in the spirit of a modular patch: a clock
// samples white noise, the held value is quantized to a scale, and the
// resulting pitch glides to each new note before reaching an oscillator.
// Two kinds of glide are offered:
//   - linear slew limiter: the pitch moves at a fixed rate in semitones per
//     second, so a large interval takes longer than a small one (like the
//     "slew" modules and the portamento of many analog synths):
//       y[n] = y[n-1] + clamp(x[n] - y[n-1], -rate/SR, +rate/SR)
//   - exponential lag: a one-pole low-pass on the pitch, which covers any
//     interval in about the same time (like an RC glide circuit).
// The glide works on the pitch in semitones, not on the frequency, so that
// it sounds even across the range.
//
// Signal flow: clock -> sample-and-hold(noise) -> scale quantizer
//              -> glide (linear or exponential) -> frequency -> voice
// Techniques: ba.latch as a sample and hold, a scale table read with
// ba.selectn, the slew limiter written from primitives with ~, min and max,
// si.smooth with ba.tau2pole for the lag, a pitch bargraph.

declare name "Sample and Hold Glide";
declare description "Clocked sample-and-hold random melody, quantized to a scale, with linear or exponential glide";
declare category "control";
declare tags "sample and hold, slew limiter, portamento, glide, random, quantizer, scale";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate      = hslider("h:[0]Clock/[0]Rate [unit:Hz]", 4, 0.2, 20, 0.01);
scale     = nentry("h:[0]Clock/[1]Scale [style:menu{'Chromatic':0;'Major':1;'Minor pentatonic':2}]", 2, 0, 2, 1);
low       = hslider("h:[0]Clock/[2]Lowest note [unit:MIDI]", 48, 24, 84, 1);
range     = hslider("h:[0]Clock/[3]Range [unit:oct]", 2, 0, 4, 1);
glideType = nentry("h:[1]Glide/[0]Type [style:radio{'Linear':0;'Exponential':1}]", 0, 0, 1, 1);
slewRate  = hslider("h:[1]Glide/[1]Linear rate [unit:st/s]", 60, 1, 500, 1);
lagTime   = hslider("h:[1]Glide/[2]Exponential time [unit:ms]", 60, 1, 1000, 1) / 1000;
level     = hslider("h:[1]Glide/[3]Level [unit:dB]", -9, -60, 0, 0.1) : ba.db2linear : si.smoo;

// clock: one tick per period
tick = os.lf_sawpos(rate) <: (_ < _');

// a new random value in [0, 1) at each tick
held = (no.noise + 1) / 2 : ba.latch(tick);

// scale degrees in semitones: chromatic is the identity
degrees = 12, 7, 5 : ba.selectn(3, scale);
major(d) = (0, 2, 4, 5, 7, 9, 11) : ba.selectn(7, d);
minorPenta(d) = (0, 3, 5, 7, 10) : ba.selectn(5, d);
semitone(d) = d, major(d), minorPenta(d) : ba.selectn(3, scale);

quantize(u) = low + 12 * octave + semitone(degree)
with {
    count  = max(1, range) * degrees + 1;          // notes available, top octave included
    n      = int(u * count) : min(count - 1);
    octave = int(n / degrees);
    degree = n % degrees;
};

// linear slew limiter on the pitch; the first sample jumps to the target
// so that the voice does not glide up from 0 when the program starts
slew(r) = step ~ _
with {
    maxStep = r / ma.SR;
    first = 1 - 1';
    step(prev, target) = select2(first, prev + max(0 - maxStep, min(maxStep, target - prev)), target);
};

// exponential lag, started at the first target in the same way
lag(t) = _ <: select2(1 - 1', si.smooth(ba.tau2pole(t)), _);

pitch = held : quantize <: slew(slewRate), lag(lagTime) : select2(glideType)
      : hbargraph("h:[1]Glide/[4]Pitch [unit:MIDI]", 24, 132);

voice(p) = os.sawtooth(f) * 0.5 + os.triangle(f * 1.002) * 0.5 : fi.lowpass(2, 2200)
with { f = ba.midikey2hz(p); };

process = voice(pitch) * level;
