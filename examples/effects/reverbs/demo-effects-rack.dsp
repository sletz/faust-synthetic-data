// Demo effects rack
// A complete stereo channel built in one line from the ready-made demo
// effects of demos.lib: a compressor, a three-band parametric equalizer, a
// phaser and the Zita reverb. The dm. functions are not bare algorithms but
// small applications: each one brings its own user interface (sliders,
// knobs, bypass checkboxes, meters, grouped and labelled), its defaults and
// its tooltips, so a program made of them needs no control of its own. The
// rack only chains them and places each one in a tab. The equalizer demo is
// mono: two copies side by side share the same controls, because widgets
// with the same path are one widget in Faust. The reverb, dm.zita_rev1,
// follows the GUI of the zita-rev1 reverb: an input delay, decay times in
// two bands with a crossover, high-frequency damping, two peaking
// equalizers and a dry/wet mix (-1 is fully wet, +1 fully dry). With the
// demos' own defaults the rack is quiet (about -18 dBFS peak on white
// noise): the compressor reduces by over 20 dB and the reverb's output
// level starts at -20 dB, to be raised by hand.
//
// Signal flow: L, R -> dm.compressor_demo -> 2 x dm.parametric_eq_demo
//              -> dm.phaser2_demo -> dm.zita_rev1 -> L, R
// Techniques: sequential composition of whole demo applications, tgroup
// to give each its own tab, par(i, 2, ...) of a mono demo to make it
// stereo with shared controls, the demos' own bypass checkboxes.

declare name "Demo Effects Rack";
declare description "Stereo channel rack chaining dm.compressor_demo, dm.parametric_eq_demo, dm.phaser2_demo and dm.zita_rev1, each with its own UI";
declare category "effects/reverbs";
declare tags "reverb, zita, rack, demos, compressor, equalizer, phaser, channel strip";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

dynamics  = dm.compressor_demo;                // 2 -> 2, bypass and meter included
equalizer = par(i, 2, dm.parametric_eq_demo);  // 1 -> 1 each, controls shared
modulation = dm.phaser2_demo;                  // 2 -> 2, bypass included
space     = dm.zita_rev1;                      // 2 -> 2, wet/dry and level included

process = tgroup("Rack", dynamics : equalizer : modulation : space);
