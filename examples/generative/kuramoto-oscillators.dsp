// Kuramoto oscillators
// Eight sine oscillators with slightly different natural frequencies, coupled
// as in the Kuramoto model (Kuramoto, 1975): each one speeds up or slows
// down by the average of sin(other phase - own phase) over the others, times
// the coupling strength. Below a critical coupling they drift apart and beat
// against each other; above it they lock into a common frequency and the
// beating dissolves into one steady tone. A slow "breathing" LFO moves the
// coupling across that threshold, so the ensemble keeps falling in and out
// of synchrony. A bargraph shows the order parameter (0: incoherent, 1: in
// phase).
//
// Signal flow: 8 phases -> each: natural frequency + K * mean(sin(dphase))
//              -> new phase (feedback) -> sines -> even left, odd right
// Techniques: a recursion over a bus of 8 phases (~ si.bus(N)), ba.selector
// and ro.interleave to pair each phase with all the others, par and :> for
// the sums, ma.frac to wrap the phases, an initial spread of the phases on
// the first sample (1 - 1'), hbargraph and attach for the order parameter.

declare name "Kuramoto Oscillators";
declare description "Eight coupled phase oscillators (Kuramoto model) drifting in and out of synchrony";
declare category "generative";
declare tags "kuramoto, coupled oscillators, synchronization, phase, emergence, drone, generative";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

base      = hslider("[0]Frequency [unit:Hz] [scale:log]", 110, 30, 880, 0.1) : si.smoo;
spread    = hslider("[1]Detune Spread [unit:%]", 3, 0, 20, 0.01) / 100 : si.smoo;
coupling  = hslider("[2]Coupling [unit:Hz]", 8, 0, 40, 0.01) : si.smoo;
breathing = hslider("[3]Breathing Depth", 0.8, 0, 1, 0.01) : si.smoo;
period    = hslider("[4]Breathing Period [unit:s]", 20, 2, 120, 0.1);
level     = hslider("[5]Level", 0.5, 0, 1, 0.01) : si.smoo;

N = 8;

// natural frequency of oscillator i, spread evenly around the base
omega(i) = base * (1 + spread * (2 * i / (N - 1) - 1));

// coupling strength in Hz, slowly breathing
K = coupling * (1 - breathing * (0.5 + 0.5 * cos(2 * ma.PI * os.lf_sawpos(1 / period))));

// phase i, given the N previous phases (in cycles)
advance(i) = si.bus(N) <: (ba.selector(i, N) <: si.bus(N + 1)), si.bus(N)
           : _, (ro.interleave(N, 2) : par(j, N, pull) :> /(N))
           : step
with {
    pull(own, other) = sin(2 * ma.PI * (other - own));
    step(own, c) = ma.frac(own + (1 - 1') * i / N + (omega(i) + K * c) / ma.SR);
};

phases = (si.bus(N) <: par(i, N, advance(i))) ~ si.bus(N);

// order parameter r = |mean of exp(j * 2 pi phase)|
order = si.bus(N) <: (par(i, N, cosine) :> _), (par(i, N, sine) :> _) : magnitude
with {
    cosine(p) = cos(2 * ma.PI * p);
    magnitude(c, s) = sqrt(c * c + s * s) / N;
};
meter = hbargraph("[6]Synchrony", 0, 1);

sine(p) = sin(2 * ma.PI * p);

// even oscillators to the left, odd ones to the right; the meter rides along
voices = si.bus(N) <: (par(i, N, sine) : ro.interleave(2, N / 2)
                       : par(c, 2, si.bus(N / 2) :> _)),
                      (order : meter)
       : _, ro.cross(2) : attach, _;

process = phases : voices : par(c, 2, *(level * 2 / N));
