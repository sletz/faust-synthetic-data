// Analog BBD delay
// A model of a bucket-brigade (BBD) echo pedal. A BBD chip moves the signal
// through a fixed number of capacitor stages at a clock rate: a longer delay
// means a slower clock, so the anti-aliasing filters around the chip must be
// set lower and long echoes are darker. The chip is noisy, so pedals wrap it
// in a 2:1 compander: the signal is compressed before the chip and expanded
// after it, which pushes the hiss down between notes and makes the echoes
// "breathe". The clock itself leaks a faint whine into the output.
//
// Signal flow: input -> (+ feedback) -> compressor 2:1 -> anti-alias low-pass
//              -> modulated delay (+ hiss + clock leak) -> reconstruction
//              low-pass -> expander 1:2 -> soft clip -> feedback;
//              output = dry + mix * echoes
// Techniques: de.fdelay modulated by os.osc, cutoffs of fi.lowpass derived
// from the clock rate (stages / (2 * delay)), a compander built from two
// an.amp_follower_ar envelope followers (gain sqrt(ref/env) then env/ref),
// no.noise for the hiss, ma.tanh in the feedback loop.

declare name "BBD Delay";
declare description "Bucket-brigade analog delay with clock-tracking filters, compander, hiss and clock leak";
declare category "effects/delays";
declare tags "delay, echo, analog, bbd, compander, chorus, vintage";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

time      = hslider("h:BBD/[0]Time [unit:ms]", 300, 20, 600, 1) : si.smoo;
feedback  = hslider("h:BBD/[1]Feedback", 0.5, 0, 0.95, 0.01);
modRate   = hslider("h:BBD/[2]Mod Rate [unit:Hz]", 0.5, 0.05, 8, 0.01);
modDepth  = hslider("h:BBD/[3]Mod Depth [unit:ms]", 1.5, 0, 10, 0.01);
noiseLvl  = hslider("h:BBD/[4]Noise [unit:dB]", -60, -90, -30, 1) : ba.db2linear : si.smoo;
mix       = hslider("h:BBD/[5]Mix", 0.5, 0, 1, 0.01) : si.smoo;

STAGES   = 4096;   // capacitor stages of the chip (an MN3005 has 4096)
MAXDELAY = 2 ^ 16; // samples: 610 ms at 96 kHz

// clock rate of the chip for the current delay: each sample takes two clock
// ticks per stage, so clock = stages / (2 * delay)
clock = STAGES / (2 * time / 1000);

// the chip passes at most half the clock; the filters sit a bit below that
bandwidth = min(clock * 0.4, 0.45 * ma.SR);

// 2:1 compander around the chip, both sides referenced to the same level
REF = 0.25;
envelope = an.amp_follower_ar(0.005, 0.08);
compress(x) = x * sqrt(REF / max(1e-4, envelope(x)));
expand(x)   = x * envelope(x) / REF;

// the chip itself: a delay modulated by a slow LFO, plus hiss and clock leak
chip = de.fdelay(MAXDELAY, d) : +(hiss + leak)
with {
    d    = (time + modDepth * (1 + os.osc(modRate)) / 2) * ma.SR / 1000;
    hiss = noiseLvl * no.noise;
    // a whine, audible on long delays; left out when the clock is above Nyquist
    leak = noiseLvl * 0.5 * os.osc(clock) * (clock < 0.45 * ma.SR);
};

bbd = compress
    : fi.lowpass(4, bandwidth)   // anti-aliasing filter before the chip
    : chip
    : fi.lowpass(4, bandwidth)   // reconstruction filter after the chip
    : expand
    : fi.dcblocker
    : ma.tanh;                   // the output stage clips softly

echo = (+ : bbd) ~ *(feedback);

process = _ <: _, (echo : *(mix)) :> *(0.7);
