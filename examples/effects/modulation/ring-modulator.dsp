// Ring modulator
// Multiplies the input by a sine carrier. Each input frequency f is replaced
// by two new ones, f + fc and f - fc (the sum and difference sidebands), and
// the original disappears: harmonic sounds turn metallic and bell-like, and a
// voice becomes the robotic voice of old science-fiction films. A bias
// control adds a constant to the carrier, moving from pure ring modulation
// (bias 0, no original left) to amplitude modulation (bias 1, the original
// plus the sidebands). An LFO can wobble the carrier frequency, and a low
// carrier (a few hertz) turns the effect into a tremolo with phase flips.
//
// Signal flow: carrier = bias + (1 - bias) * sin(fc * (1 + lfo))
//              output = (1 - mix) * input + mix * input * carrier
// Techniques: os.osc with an exponentially modulated frequency (a vibrato on
// the carrier in octaves), a crossfade between ring and amplitude
// modulation, si.smoo on every control that enters the multiplication.

declare name "Ring Modulator";
declare description "Sine-carrier ring modulator with bias towards amplitude modulation and a carrier LFO";
declare category "effects/modulation";
declare tags "ring modulation, amplitude modulation, sidebands, carrier, lfo, metallic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

carrierFreq = hslider("[0]Frequency [unit:Hz] [scale:log]", 440, 1, 5000, 0.1) : si.smoo;
lfoRate     = hslider("[1]LFO Rate [unit:Hz]", 0.5, 0.01, 20, 0.01);
lfoDepth    = hslider("[2]LFO Depth [unit:oct]", 0, 0, 2, 0.01) : si.smoo;
bias        = hslider("[3]Bias", 0, 0, 1, 0.01) : si.smoo;
mix         = hslider("[4]Mix", 1, 0, 1, 0.01) : si.smoo;

// carrier frequency wobbling by up to `lfoDepth` octaves around its value
fc = carrierFreq * pow(2, lfoDepth * os.osc(lfoRate));

carrier = bias + (1 - bias) * os.osc(fc);

process = _ <: *(1 - mix), *(carrier * mix) :> *(0.9);
