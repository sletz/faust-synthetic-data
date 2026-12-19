// Freeverb / Zita A/B
// An A/B comparison of two classic stereo reverbs from demos.lib, each one
// with its own ready-made interface. dm.freeverb_demo is Jezar's Freeverb
// (eight parallel lowpass-feedback combs and four series allpasses per
// channel, the right channel offset by the stereo spread), with Damp, Room
// Size, Stereo Spread and Wet controls. dm.zita_light is the "light" version
// of the Zita reverb (an 8 x 8 feedback delay network with allpass
// diffusion, after F. Adriaensen's zita-rev1), reduced to two controls, a
// dry/wet mix (-1 fully wet, +1 fully dry) and an output level, the decay
// times and crossover being fixed at zita-rev1's defaults (3 s low, 2 s mid,
// 200 Hz, 6 kHz damping). Both process the input all the time; a selector
// crossfades between their outputs in about 20 ms, so the switch can be
// flipped while the music plays to compare the two tails. The Freeverb
// output is trimmed by 3 dB so that both reach similar loudness on noise.
//
// License: dm.freeverb_demo is LGPL-2.1-or-later in demos.lib (declared
// with the spelling "licence" there), so this file is LGPL-2.1-or-later too.
//
// Signal flow: L, R -> dm.freeverb_demo -> * 0.7 * (1 - w) --+
//              L, R -> dm.zita_light    -> * w ---------------+-> L, R
// Techniques: two complete demo applications run in parallel on a split
// stereo input (<: then :>), their own UI kept as is, a smoothed selector
// weight for a click-free A/B switch.

declare name "Freeverb Zita A/B";
declare description "A/B comparison of dm.freeverb_demo and dm.zita_light with a click-free switch";
declare category "effects/reverbs";
declare tags "reverb, freeverb, zita, comparison, demos, stereo, fdn";
declare author "faust-synthetic-data";
declare license "LGPL-2.1-or-later";
declare version "1.0";

import("stdfaust.lib");

listen = checkbox("[0]Listen to Zita [tooltip:Off: Freeverb, on: Zita Light]");
w = listen : si.smoo; // 0 = Freeverb, 1 = Zita, gliding between them

freeverbSide = dm.freeverb_demo : *(0.7 * (1 - w)), *(0.7 * (1 - w));
zitaSide     = dm.zita_light : *(w), *(w);

process = hgroup("A-B", _, _ <: freeverbSide, zitaSide :> _, _);
