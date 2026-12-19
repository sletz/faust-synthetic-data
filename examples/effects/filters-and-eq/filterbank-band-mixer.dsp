// Five-band splitter mixer
// Splits the signal into five frequency bands with a Butterworth filter bank
// whose bands add back up to a flat magnitude response, then mixes them
// again with a level, a mute and a solo per band, as on a mixing console.
// With every level at 0 dB the output has the spectrum of the input (only
// the phase is changed), so the bands can be muted, soloed or rebalanced to
// hear what each range of the spectrum contributes: the boom, the body,
// the presence, the air. The four crossovers are spaced by a constant number
// of octaves above the lowest one, so they always stay in ascending order.
//
// Signal flow: input -> fi.filterbank(3, f1..f4) -> 5 bands (highest first)
//              -> level * (mute/solo logic) per band -> sum -> output
// Techniques: fi.filterbank with signal crossovers (odd order 3: the bands
// sum to an allpass), its outputs matched to the band strips by reversing
// the index in a par, solo logic with a sum over the solo checkboxes and
// select2, si.smoo on the band gains so that mute and solo do not click,
// labels numbered with %b, vgroup/hgroup for the console layout, par()
// for stereo.

declare name "Five-Band Splitter Mixer";
declare description "Stereo five-band Butterworth filter bank with level, mute and solo per band; flat when every level is 0 dB";
declare category "effects/filters-and-eq";
declare tags "filterbank, crossover, band splitter, mute, solo, multiband, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

NB = 5;                                  // number of bands

f1      = hgroup("[0]Crossovers", hslider("[0]Lowest [unit:Hz] [scale:log]", 120, 40, 300, 1)) : si.smoo : max(40);
spacing = hgroup("[0]Crossovers", hslider("[1]Spacing [unit:oct]", 2, 1, 2, 0.01)) : si.smoo : max(1);

// crossover i (0..3), in ascending order
crossover(i) = f1 * pow(2, i * spacing) : min(0.45 * ma.SR);

// band b counted from the lowest (0) to the highest (4)
strip(b, x) = hgroup("[1]Bands", vgroup("[%b]Band %b", x));
level(b) = strip(b, vslider("[0]Level [unit:dB]", 0, -24, 12, 0.1));
mute(b)  = strip(b, checkbox("[1]Mute"));
solo(b)  = strip(b, checkbox("[2]Solo"));

anySolo = sum(b, NB, solo(b)) > 0;

// a soloed band plays when any solo is on; otherwise an unmuted one does
active(b) = select2(anySolo, 1 - mute(b), solo(b));
gain(b)   = ba.db2linear(level(b)) * active(b) : si.smoo;

output = hslider("[2]Output [unit:dB]", -1, -24, 6, 0.1) : ba.db2linear : si.smoo;

// fi.filterbank outputs the highest band first: band index b = NB-1-k
mixer = fi.filterbank(3, par(i, NB - 1, crossover(i)))
      : par(k, NB, *(gain(NB - 1 - k)))
      :> *(output);

process = par(c, 2, mixer);
