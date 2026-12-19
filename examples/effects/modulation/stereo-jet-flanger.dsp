// Stereo jet flanger
// The "jet plane" sweep of tape flanging: a copy of the signal, delayed by
// a few milliseconds that rise and fall slowly, is added to the signal, and
// the comb of notches this creates glides up and down the spectrum. Feedback
// turns the notches into a metallic, whistling resonance; the inverted mode
// subtracts the delayed copy instead, which hollows out the bass. The two
// channels follow the same triangle LFO with an adjustable phase offset, so
// their combs move apart and the sweep spreads across the stereo field.
//
// Signal flow: triangle LFO (left), LFO + offset (right) -> delay in ms
//              -> samples; L,R -> pf.flanger_stereo(delay L, delay R, depth,
//              feedback, invert) -> output level -> L,R
// Techniques: pf.flanger_stereo with its delays computed in samples from
// milliseconds and ma.SR, a triangle LFO derived from the phase of
// os.lf_sawpos (phase offset with ma.frac), the delay kept inside the
// line's power-of-two maximum length.

declare name "Stereo Jet Flanger";
declare description "Stereo flanger with triangle LFO, stereo phase offset, feedback and inverted mode";
declare category "effects/modulation";
declare tags "flanger, jet, comb filter, stereo, lfo, feedback, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

DMAX = 2048;   // maximum delay in samples (power of 2): 21 ms at 96 kHz

rate     = hslider("[0]Rate [unit:Hz] [scale:log]", 0.15, 0.02, 5, 0.01);
minDelay = hslider("[1]Min delay [unit:ms]", 0.5, 0.1, 5, 0.01) : si.smoo;
sweep    = hslider("[2]Sweep [unit:ms]", 4, 0, 12, 0.01) : si.smoo;
spread   = hslider("[3]Stereo offset [unit:deg]", 90, 0, 180, 1) / 360;
feedback = hslider("[4]Feedback", 0.6, 0, 0.95, 0.01) : si.smoo;
depth    = hslider("[5]Depth", 1, 0, 1, 0.01) : si.smoo;
invert   = checkbox("[6]Invert");
level    = hslider("[7]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

// triangle between 0 and 1 from a phase in [0, 1)
triangle(ph) = 1 - abs(2 * ph - 1);

phase = os.lf_sawpos(rate);

// delay in samples for an LFO phase offset (in cycles)
delayAt(offset) = (minDelay + sweep * triangle(ma.frac(phase + offset))) * ma.SR / 1000
                : max(1) : min(DMAX - 1);

process = pf.flanger_stereo(DMAX, delayAt(0), delayAt(spread), depth, feedback, invert)
        : par(c, 2, *(level));
