// Shepard-Risset glissando
// The auditory illusion of a tone that rises (or falls) forever. Ten sine
// components one octave apart glide together; each one's loudness follows a
// bell curve over the logarithm of its frequency, so components fade in at
// the bottom of the range and fade out at the top. When a component reaches
// the top, it wraps around to the bottom where it is silent, and the ear
// never hears the jump. After Roger Shepard's discrete tones (1964) and
// Jean-Claude Risset's continuous version.
//
// Signal flow: slow position ramp -> 10 components at octave offsets: log
//              position -> frequency (fmin * 2^(x * N)) and raised-cosine
//              amplitude -> sines -> sum
// Techniques: a slow phase accumulator with ~ and ma.frac shared by all
// components, each offset by i/N; frequency exponential in the position;
// amplitude 0.5 - 0.5*cos(2*pi*x) that is zero at the wrap; par(i, 10, ...)
// and :> for the sum; the direction flips the sign of the increment.

declare name "Shepard-Risset Glissando";
declare description "Endlessly rising or falling Shepard-Risset glissando from ten octave-spaced sines with a bell-shaped spectral envelope";
declare category "synthesizers/additive-and-organ";
declare tags "shepard tone, risset, glissando, illusion, additive, octaves, generator";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

speed     = hslider("[0]Speed [unit:oct/s]", 0.1, 0, 1, 0.001);
direction = nentry("[1]Direction [style:menu{'Up':0;'Down':1}]", 0, 0, 1, 1);
bottom    = hslider("[2]Lowest Frequency [unit:Hz] [scale:log]", 30, 15, 100, 0.1);
level     = hslider("[3]Level [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear : si.smoo;

N = 10;   // components, spanning N octaves above `bottom`

// position in [0, 1): one unit = N octaves
increment = speed / N / ma.SR * select2(direction, 1, -1);
position = (+(increment) : ma.frac) ~ _;

layer(i) = os.osc(bottom * 2 ^ (x * N)) * (0.5 - 0.5 * cos(2 * ma.PI * x))
with { x = ma.frac(position + i / N); };

process = par(i, N, layer(i)) :> *(level * 0.4);
