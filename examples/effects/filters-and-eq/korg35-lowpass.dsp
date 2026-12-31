// Korg 35 low-pass
// The low-pass filter of the small Korg synthesizers of 1978, a Sallen-Key
// circuit of two poles with its resonance taken around the loop, played here
// by the sound itself: the level of the input and a slow oscillator move the
// cutoff. It falls by 12 dB per octave only, half as much as a transistor
// ladder, and keeps its low frequencies when the resonance rises, which gives
// the squelch it is known for. The filter of the library is linear; Drive and
// the soft clipping after it stand in for the diodes of the circuit.
//
// The library takes the cutoff on a logarithmic scale, 0 for 20 Hz and 1 for
// 20 kHz. A modulation in octaves is then a plain sum, 1/9.97 for each octave.
//
// Signal flow: input -> drive -> Korg 35 low-pass -> tanh -> output level
//              level of the input, LFO -> octaves -> cutoff
// Techniques: ve.korg35LPF and its logarithmic frequency, an.amp_follower_ar as
// a modulation source, sums in octaves rather than products in hertz, one
// cutoff shared by the two channels.

declare name "Korg 35 Low-Pass";
declare description "Resonant two-pole Korg 35 low-pass filter with drive, moved by the input level and an LFO";
declare category "effects/filters-and-eq";
declare tags "filter, korg 35, ms-20, sallen-key, resonance, auto-filter, envelope follower, lfo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

cutoff = hslider("h:[0]Filter/[0]Cutoff [unit:Hz] [scale:log]", 500, 40, 12000, 1);
peak   = hslider("h:[0]Filter/[1]Peak [tooltip:resonance, close to self-oscillation at the end]", 6, 0.8, 9.5, 0.01)
       : si.smoo : max(0.8);
drive  = hslider("h:[0]Filter/[2]Drive [unit:dB]", 6, 0, 30, 0.1) : ba.db2linear : si.smoo;
level  = hslider("h:[0]Filter/[3]Level [unit:dB]", -6, -40, 6, 0.1) : ba.db2linear : si.smoo;

follow = hslider("h:[1]Movement/[0]Envelope [unit:oct] [tooltip:octaves for an input at full scale]", 4, -6, 6, 0.01) : si.smoo;
depth  = hslider("h:[1]Movement/[1]LFO Depth [unit:oct]", 0.5, 0, 3, 0.01) : si.smoo;
rate   = hslider("h:[1]Movement/[2]LFO Rate [unit:Hz] [scale:log]", 0.3, 0.02, 10, 0.01);

// from hertz and from octaves to the scale of ve.korg35LPF, 0 at 20 Hz, 1 at 20 kHz
place(f) = log10(f / 20) / 3;
octaves  = *(log10(2) / 3);

moving(env) = (place(cutoff) : si.smoo) + (follow * env + depth * os.osc(rate) : octaves)
            : max(place(30)) : min(place(min(18000, 0.4 * ma.SR)));

filter(position) = *(drive) : ve.korg35LPF(position, peak) : ma.tanh : *(level);

process(l, r) = l, r : par(c, 2, filter(position))
with {
    position = moving(max(abs(l), abs(r)) : an.amp_follower_ar(0.005, 0.15) : min(1));
};
