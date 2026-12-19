// User interface layout showcase (a small synthesizer)
// A two-oscillator synthesizer whose only purpose is to show the user
// interface vocabulary of Faust in one place:
//   - groups: tgroup (tabs), hgroup (row), vgroup (column), written as
//     functions (hgroup("Name", expr)) or as label paths
//     ("h:Name/v:Sub/control"); the two forms give the same tree;
//   - ordering: a leading [n] in a label sorts the items of a group;
//   - widgets: button, checkbox, hslider, vslider, nentry, hbargraph,
//     vbargraph;
//   - styles: [style:knob], [style:menu{'a':0;'b':1}] (a drop-down list),
//     [style:radio{...}] (radio buttons), [style:led] and
//     [style:numerical] for bargraphs;
//   - [scale:log] and [scale:exp] change the travel of a slider, [unit:Hz]
//     prints a unit, [tooltip:...] adds a help text, [hidden:1] hides a
//     control (still reachable by OSC, MIDI or sensors).
// A label path is relative to the group in which the control is used, and
// "../" goes up one group. Every widget has an address made of its group
// names and its label, with spaces turned into underscores and the
// metadata removed: /UI_Showcase/Oscillators/Osc_1/Wave...
// The `gate` checkbox plays the drone, so the patch sounds when it is on.
//
// Signal flow: 2 oscillators (wave menu, octave, detune) -> mix
//              -> filter (type radio, cutoff, resonance) -> amp -> meters
// Techniques: UI groups and metadata, ba.selectn for menus and radios,
// fi.resonlp/resonhp/resonbp, attach to show meters without changing the
// signal.

declare name "UI Showcase";
declare description "Two-oscillator synth that demonstrates every Faust UI group, widget and style metadata";
declare category "interfaces";
declare tags "ui, groups, tgroup, knob, menu, radio, bargraph, metadata, layout";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// --- tabs, each tab a group; the tab bar itself is tgroup
synth = tgroup("UI Showcase", hgroup("[0]Oscillators", osc(1) + osc(2) : *(0.5))
                              : filter
                              : vgroup("[2]Amp", amp));

// --- one oscillator column; %n is replaced by the argument in the labels
osc(n) = vgroup("Osc %n", wave(shape, f) * oscLevel)
with {
    shape    = nentry("[0]Wave [style:menu{'Sine':0;'Triangle':1;'Saw':2;'Square':3}]", n + 1, 0, 3, 1);
    octave   = nentry("[1]Octave", n - 2, -2, 2, 1);
    detune   = hslider("[2]Detune [unit:cent] [style:knob]", (n - 1) * 8, -50, 50, 0.1);
    oscLevel = vslider("[3]Level", 0.8, 0, 1, 0.01) : si.smoo;
    f = pitch * 2 ^ (octave + detune / 1200) : si.smoo;
};

wave(shape, f) = os.osc(f), os.triangle(f), os.sawtooth(f), os.square(f) : ba.selectn(4, shape);

// --- a label path is relative to the group where the control is used:
// pitch is used inside "Osc 1" and "Osc 2", and "../" climbs to their
// parent row, so both uses name the same slider, shown once in the
// Oscillators row
pitch = hslider("../[9]Pitch [unit:Hz] [scale:log] [tooltip:frequency of the oscillators at octave 0]",
                220, 40, 1000, 0.1);

// --- filter: the type as radio buttons, cutoff on a log knob. No group
// function here: the "h:[1]Filter/" prefix of the labels builds the row
// (inside the tabs, since the filter is used inside the tgroup)
filter = _ <: fi.resonlp(fc, q, 1), fi.resonhp(fc, q, 1), fi.resonbp(fc, q, 1) : ba.selectn(3, kind)
with {
    kind = hslider("h:[1]Filter/[0]Type [style:radio{'Low-pass':0;'High-pass':1;'Band-pass':2}]", 0, 0, 2, 1);
    fc   = hslider("h:[1]Filter/[1]Cutoff [unit:Hz] [scale:log] [style:knob]", 1200, 50, 12000, 1) : si.smoo;
    q    = hslider("h:[1]Filter/[2]Resonance [style:knob] [scale:exp]", 2, 0.7, 12, 0.01) : si.smoo;
};

// --- amplifier: the gate checkbox, a volume, a hidden fine trim, an accent
// button and meters
amp = *(g) : meters
with {
    gate   = checkbox("[0]gate [tooltip:plays the drone]");
    volume = vslider("[1]Volume [unit:dB]", -12, -60, 0, 0.1) : ba.db2linear;
    trim   = hslider("[2]Trim [hidden:1] [unit:dB]", 0, -6, 6, 0.1) : ba.db2linear;
    accent = button("[6]Accent [tooltip:hold for +6 dB]");
    g      = gate * volume * trim * (1 + accent) : si.smooth(ba.tau2pole(0.01));
    levelDb(x) = abs(x) : an.amp_follower_ar(0.001, 0.2) : ba.linear2db;
    meters(x) = x : attach(_, levelDb(x) : vbargraph("[3]Level [unit:dB]", -60, 0))
                  : attach(_, levelDb(x) : hbargraph("[4]Value [style:numerical] [unit:dB]", -60, 0))
                  : attach(_, abs(x) > 0.99 : vbargraph("[5]Clip [style:led]", 0, 1));
};

process = synth;
