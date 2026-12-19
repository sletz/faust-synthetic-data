// Chebyshev waveshaping synthesis
// Waveshaping synthesis (Le Brun, Arfib, 1979) passes a sine through a fixed
// nonlinear function. When the function is a weighted sum of Chebyshev
// polynomials T_k, a full-amplitude sine comes out with exactly the harmonic
// k at the weight of T_k: T_k(cos t) = cos(k t). So six harmonic sliders
// directly set the spectrum. Driving the shaper with a smaller sine (the
// distortion index) gives fewer harmonics, so an envelope on the index makes
// the tone brighten at the attack and mellow as it decays, like a filter
// envelope.
//
// Signal flow: freq -> cosine * index (envelope) -> sum of c_k * T_k(x)
//              -> DC blocker -> normalization -> amplitude envelope -> gain
// Techniques: ma.chebychevpoly with a list of run-time coefficients (the
// harmonic sliders); os.oscp with a phase of pi/2 to get a cosine; en.adsr
// on the index and on the amplitude; fi.dcblocker, because the even
// polynomials produce an offset when the index is below 1.

declare name "Chebyshev Waveshaping";
declare description "Waveshaping synthesis with a Chebyshev polynomial shaper: harmonic sliders and an index envelope";
declare category "synthesizers/wavetable";
declare tags "waveshaping, chebyshev, harmonics, distortion index, polynomial, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 3000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

harmonic(k, init) = vslider("h:[0]Harmonics/[%k]H%k", init, 0, 1, 0.01) : si.smoo;
h1 = harmonic(1, 1);
h2 = harmonic(2, 0.5);
h3 = harmonic(3, 0.6);
h4 = harmonic(4, 0.2);
h5 = harmonic(5, 0.35);
h6 = harmonic(6, 0.1);

indexMin = hslider("h:[1]Index/[0]Minimum", 0.3, 0, 1, 0.01) : si.smoo;
decay    = hslider("h:[1]Index/[1]Decay [unit:s]", 0.8, 0.01, 5, 0.01);
release  = hslider("h:[1]Index/[2]Release [unit:s]", 0.3, 0.01, 5, 0.01);

// distortion index: 1 at the attack, down to indexMin
indexEnv = indexMin + (1 - indexMin) * en.adsr(0.005, decay, 0, release, gate);

cosine = os.oscp(freq, ma.PI / 2);

shaper = ma.chebychevpoly((0, h1, h2, h3, h4, h5, h6));

// keep the peak level independent of the harmonic settings
norm = 1 / max(0.1, h1 + h2 + h3 + h4 + h5 + h6);

process = cosine * indexEnv : shaper : fi.dcblocker
        : *(norm * en.adsr(0.005, 0.5, 0.7, release, gate) * gain * 0.25);
