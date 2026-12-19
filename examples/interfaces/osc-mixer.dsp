// OSC-controllable mixer (addresses and aliases)
// A four-channel stereo mixer laid out so that its Open Sound Control
// interface is clean. In the OSC architectures (faust2jaqt -osc,
// faust2caqt -osc...), every widget answers at an address built from the
// labels of its groups and its own label: spaces become underscores,
// metadata are removed, and the characters  * , / ? [ ] { }  become
// hyphens. Here the addresses are
//   /Mixer/Ch_0/Level  /Mixer/Ch_0/Pan  /Mixer/Ch_0/Mute   ... up to Ch_3
//   /Mixer/Master/Level
// and a message such as  /Mixer/Ch_2/Level 0.5  moves a fader. Some rules
// that keep addresses usable:
//   - one top group ("Mixer") gives every address a common root (without
//     it the compiler adds one named after the file);
//   - %i in a label numbers the copies made by par;
//   - short labels without punctuation; the units and tooltips go in
//     metadata, which do not enter the address.
// [osc:/path min max] adds an alias: the widget also answers to a message
// sent by another application, for example a TouchOSC fader that sends
// /1/fader1 with values in [0, 1], mapped to the range of the widget. Here
// the four faders of TouchOSC's first page drive the channel levels and
// its fifth fader the master. "/*" "get" asks the application for its
// complete list of addresses.
//
// Signal flow: 4 mono inputs -> level, mute, constant-power pan
//              -> stereo sum -> master level -> L, R
// Techniques: par with %i labels, hgroup/vgroup to shape the address tree,
// [osc:...] aliases built with %i, si.smoo on every fader.

declare name "OSC Mixer";
declare description "Four-channel stereo mixer with clean OSC addresses and TouchOSC aliases";
declare category "interfaces";
declare tags "osc, open sound control, mixer, address, alias, touchosc, remote control";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 4;

// a mixer strip; the alias of channel i is TouchOSC's fader i+1
strip(i) = vgroup("Ch %i", *(level * (1 - mute)) : pan)
with {
    j     = i + 1;
    level = vslider("[0]Level [osc:/1/fader%j 0 1]", 0.7, 0, 1, 0.01) : si.smoo;
    p     = hslider("[1]Pan [style:knob]", (i - 1.5) / 1.5, -1, 1, 0.01) : si.smoo;
    mute  = checkbox("[2]Mute") : si.smoo;
    pan   = _ <: *(cos(a)), *(sin(a)) with { a = (p + 1) * ma.PI / 4; };
};

master = vgroup("Master", par(k, 2, *(gain)))
with { gain = vslider("[0]Level [osc:/1/fader5 0 1]", 0.5, 0, 1, 0.01) : si.smoo; };

process = hgroup("Mixer", par(i, N, strip(i)) :> master);
