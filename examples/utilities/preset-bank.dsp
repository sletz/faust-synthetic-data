// Preset bank with environments
// A stereo channel strip (high-pass, low shelf, mid peak, high shelf, trim)
// whose settings come from a bank of presets: flat, voice, acoustic
// guitar, bass and telephone. Each preset is an `environment { ... }`, a
// group of named definitions with no expression attached, read with the
// dot: `voice.hpf` is 90. Environments act as records and as namespaces:
//   - every preset has the same fields, so a function can take a preset as
//     an argument and read a field of it: `hpfOf(p) = p.hpf;`
//   - `field(get)` applies such a reader to each preset and chooses among
//     the results at run time with ba.selectn: the menu switches presets
//     while the program runs, and the values are smoothed;
//   - the processing functions themselves live in a `strip` environment, a
//     namespace (strip.eq, strip.highpass), the way stdfaust.lib groups the
//     libraries under fi., os., re.
// `environment` is a keyword: a definition cannot be named `environment`.
// An Amount control morphs from flat (0) to the chosen preset (1): gains
// in dB and the high-pass frequency are scaled, the other frequencies are
// those of the preset.
//
// Signal flow: L, R -> high-pass -> low shelf -> peak -> high shelf -> trim
// Techniques: environment as a record and a namespace, functions taking an
// environment as argument (p.field), lambda readers \(p).(p.field),
// ba.selectn over the bank, si.smoo on the selected values, fi.highpass,
// first-order fi.lowshelf and fi.highshelf (gentle, and transparent at 0 dB:
// the 3rd-order shelves shift the phase even when flat), fi.peak_eq_cq.

declare name "Preset Bank";
declare description "Stereo channel strip whose EQ presets are environments chosen from a menu and morphed from flat";
declare category "utilities";
declare tags "environment, presets, namespace, channel strip, equalizer, menu";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// ---------------- the bank: one environment per preset, same fields
// hpf: high-pass (Hz); low/mid/high: gains (dB); lowF, midF, highF: Hz;
// midQ: quality of the peak; trim: output gain (dB)
flat      = environment { hpf = 20;  low = 0;  lowF = 120; mid = 0;  midF = 1000; midQ = 0.7; high = 0;   highF = 6000; trim = 0;  };
voice     = environment { hpf = 90;  low = -3; lowF = 200; mid = 3;  midF = 3000; midQ = 1.0; high = 2;   highF = 9000; trim = -4; };
guitar    = environment { hpf = 70;  low = -4; lowF = 250; mid = -3; midF = 800;  midQ = 1.4; high = 4;   highF = 7000; trim = -3; };
bass      = environment { hpf = 35;  low = 4;  lowF = 90;  mid = -4; midF = 400;  midQ = 1.0; high = 2;   highF = 3000; trim = -5; };
telephone = environment { hpf = 400; low = -6; lowF = 500; mid = 6;  midF = 1500; midQ = 0.8; high = -24; highF = 3400; trim = -6; };

NP = 5;   // number of presets

// ---------------- the processing functions, grouped in a namespace
strip = environment {
    highpass(f) = fi.highpass(2, f);
    eq(lg, lf, mg, mf, mq, hg, hf) = fi.lowshelf(1, lg, lf) : fi.peak_eq_cq(mg, mf, mq) : fi.highshelf(1, hg, hf);
    trim(db) = *(ba.db2linear(db));
};

// ---------------- controls
choice = nentry("[0]Preset [style:menu{'Flat':0;'Voice':1;'Acoustic guitar':2;'Bass':3;'Telephone':4}]", 1, 0, NP - 1, 1) : int;
amount = hslider("[1]Amount", 1, 0, 1, 0.01) : si.smoo;

// read one field of every preset (get is a function of an environment)
// and keep the chosen one; smoothed, never below `least`
field(get, least) = ba.selectn(NP, choice, get(flat), get(voice), get(guitar), get(bass), get(telephone))
                  : si.smoo : max(least);

// gains scale with amount (0 dB when amount = 0)
gainOf(get) = field(get, -60) * amount;

hpfHz = 20 + (field(\(p).(p.hpf), 20) - 20) * amount;
lowDb = gainOf(\(p).(p.low));   midDb = gainOf(\(p).(p.mid));
highDb = gainOf(\(p).(p.high)); trimDb = gainOf(\(p).(p.trim));
lowHz = field(\(p).(p.lowF), 20);  midHz = field(\(p).(p.midF), 20);
midQ  = field(\(p).(p.midQ), 0.3); highHz = field(\(p).(p.highF), 200);

channel = strip.highpass(hpfHz)
        : strip.eq(lowDb, lowHz, midDb, midHz, midQ, highDb, highHz)
        : strip.trim(trimDb);

process = par(i, 2, channel);
