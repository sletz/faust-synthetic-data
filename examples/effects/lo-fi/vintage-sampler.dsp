// Vintage 12-bit sampler
// Emulates the signal path of a late-eighties sampling drum machine or
// sampler, whose punchy, slightly gritty sound came from a low sample rate,
// a 12-bit converter and analog filters around it:
// 1. the input is driven into the converter, which clips hard at full scale;
// 2. a steep anti-aliasing filter (an elliptic low-pass) removes what the low
//    rate cannot represent;
// 3. the signal is held at the reduced rate;
// 4. it is quantized to 12 bits (or fewer), optionally through a mu-law
//    compander, which keeps the quiet details finer than linear quantization;
// 5. a reconstruction filter (the same elliptic low-pass) smooths the steps.
// With the filters off, the aliasing and the steps stay audible.
//
// ba.downSample holds each sample for int(SR / rate) samples: the effective
// rate is the host rate divided by an integer, at or above the chosen rate.
//
// Signal flow (each channel): input -> drive -> hard clip -> elliptic LPF
//   -> hold (reduced rate) -> 12-bit (mu-law) quantizer -> elliptic LPF -> level
// Techniques: fi.lowpass6e (sixth-order elliptic), ba.downSample,
// ba.bitcrusher and ba.mulaw_bitcrusher, select2 for the switches, par for
// stereo.

declare name "Vintage 12-bit Sampler";
declare description "Late-80s sampler emulation: drive, elliptic filters, reduced rate and 12-bit mu-law quantization";
declare category "effects/lo-fi";
declare tags "sampler, 12-bit, vintage, decimation, quantization, mu-law, elliptic filter, lo-fi";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

rate    = hslider("[0]Rate [unit:Hz] [scale:log]", 11025, 4000, 22050, 1);
bits    = hslider("[1]Bits", 12, 6, 16, 1);
compand = checkbox("[2]Mu-law");
mu      = hslider("[3]Mu", 15, 1, 255, 1);
filters = 1 - checkbox("[4]Filters off");
drive   = hslider("[5]Drive [unit:dB]", 3, -12, 18, 0.1) : ba.db2linear : si.smoo;
level   = hslider("[6]Level [unit:dB]", -4, -30, 0, 0.1) : ba.db2linear : si.smoo;

// The analog filters of the sampler, at 42% of the reduced rate
analogFilter = _ <: _, fi.lowpass6e(0.42 * rate) : select2(filters);

converterClip = max(-1) : min(1);

quantizer = _ <: ba.bitcrusher(bits), ba.mulaw_bitcrusher(mu, bits) : select2(compand);

channel = *(drive)
        : converterClip
        : analogFilter
        : ba.downSample(rate)
        : quantizer
        : analogFilter
        : *(level);

process = par(i, 2, channel);
