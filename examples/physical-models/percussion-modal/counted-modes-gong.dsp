// Gong with as many modes as can be heard
// A large gong has hundreds of modes. They are born together, but the high ones
// die in a fraction of a second and the low ones ring for half a minute: after a
// few seconds, most of the work of a bank of filters goes to modes that nobody
// hears. Here the modes are computed one after the other by a loop, and the
// length of the loop is a signal: 400 turns per sample when the gong is struck,
// 127 after five seconds, 17 after twenty, none when it is silent.
//
// `par(k, 400, mode(k))` cannot do this: its size is a constant, and each mode
// is a piece of the circuit. `(count, x) : ondemand(turn)` runs its body `count`
// times in the sample. Inside, time goes by turns: `'` and `~` go from
// one mode to the next, not from one sample to the next. What a mode must
// remember until the next sample is therefore kept in a table, at its number.
//
// A table is read and written on the same turn, and the value to write depends
// on the value read: a loop, which `~` closes with a delay of one turn. The
// program uses that delay: on each turn it reads the state of the *next* mode, and
// `~` brings it when that mode has its turn.
//
// Weyl's law gives the frequencies: the modes of a plate are, on average, equally
// spaced. The turn of a mode is a mass on a spring, whose two
// coefficients come from tables computed once; both states stay accurate in
// single precision, even for a slow mode.
//
// Measured at 48 kHz, one stroke and 30 s of sound: 0.8 s to compute, 4.4 s with
// "Always all of them". A `par` of the same 400 modes gives the same samples
// (within 5e-10) in 1.6 s: one turn of the loop costs almost three times one
// filter of a bank, which the processor computes side by side with others. The
// loop wins by the turns that it does not make.
//
// Needs faust-rs: `ondemand` is not in faust 2.98 (`declare compiler`).
//
// Signal flow: gate -> strike (a short push) -> ondemand( mode 0, 1, 2 ...:
//              state read -> mass and spring -> state written -> added to the
//              sum ) -> level
// Techniques: ondemand with a signal as its count, rwtable as the memory of a
// loop, an accumulator reset on the first turn, rdtable filled by a formula,
// a count derived from the decay times.

declare name "Counted Modes Gong";
declare description "Gong of 400 modes computed in a loop under ondemand, whose number of turns falls as the high modes die";
declare category "physical-models/percussion-modal";
declare tags "gong, modal synthesis, ondemand, variable size, rwtable, plate, weyl, cpu, faust-rs";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare compiler "faust-rs";
declare options "[midi:on][nvoices:1]";

import("stdfaust.lib");

gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

hardness = hslider("[0]Mallet hardness", 0.5, 0, 1, 0.01);
most     = hslider("[1]Most modes [tooltip:read at the strike]", 400, 2, 400, 1) : ba.sAndH(strike);
always   = checkbox("[2]Always all of them [tooltip:to compare the cost]");
level    = hslider("[3]Level [unit:dB]", -21, -40, 0, 0.1) : ba.db2linear : si.smoo;
turns    = hbargraph("[4]Modes computed", 0, 400);

MODES = 400;

// --- the modes, k from 0: a frequency in Hz, a time to fall by 60 dB in seconds.
// The golden ratio spreads the irregularities evenly.
LOWEST  = 62;
SPACING = 0.6;                       // between two modes, in parts of LOWEST
frequency(k) = LOWEST * (1 + SPACING * (k + 0.6 * ma.frac(k * 0.618034)));
LONGEST = 26;
DAMPED  = 700;                       // Hz, where the decay is half of the longest
t60(k) = LONGEST / (1 + frequency(k) / DAMPED);

// A mass on a spring, poles of radius r at the angle w: e is the spring, r2 what
// is left of the speed. They give this radius and this angle exactly.
radius(k) = ba.tau2pole(t60(k) / log(1000));
e(k)      = sqrt((1 - radius(k)) ^ 2 + 4 * radius(k) * sin(ma.PI * frequency(k) / ma.SR) ^ 2);
// where the mallet and the listener are: a sign and a weight for each mode
weight(k) = cos(2 * ma.PI * ma.frac(k * 0.754878 + 0.1)) / (1 + frequency(k) / 3000)
          * (frequency(k) < 0.45 * ma.SR);

table(f, k) = rdtable(MODES, f(ba.time), k);

// --- one turn: the mode k of this sample
turn(count, push) = step ~ (_, _) : !, !, _ : total
with {
    // the turn after the last one is the first of the next sample
    k = (\(i).(ba.if(i + 1 >= count', 0, i + 1))) ~ _;
    next = ba.if(k + 1 >= count, 0, k + 1);
    keep(x) = rwtable(MODES, 0.0, k, x, next);

    step(y1, v1) = keep(y), keep(v), y * table(weight, k)
    with {
        r = table(radius, k);
        v = r * r * v1 - table(e, k) * y1 + push;
        y = y1 + table(e, k) * v;
    };
    total(x) = (\(t).(ba.if(k == 0, 0, t) + x)) ~ _;
};

// --- the strike: a push that lasts 5 ms with a soft mallet, 0.3 ms with a hard one
strike = gate > gate';
age = (\(t).(ba.if(strike, 0, t + 1 / ma.SR))) ~ _;       // seconds since then
struck = max(gate > 0) ~ _;                                // 1 after the first strike
contact = 0.005 * 0.06 ^ hardness;
push = struck * gain * sqrt(contact / 0.0012) * (age < contact)
     * (1 - cos(2 * ma.PI * age / contact)) / (contact * ma.SR);

// --- the count. After `age` seconds the modes whose t60 is under age * 60 / 90
// have lost 90 dB. The t60 falls from one mode to the next, so the modes still
// heard are the first ones, up to the frequency where t60(k) is that time.
heard = max(2, min(most, 1 + int((limit / LOWEST - 1) / SPACING)))
with { limit = DAMPED * (LONGEST * 1.5 / max(0.001, age) - 1); };
silent = (age > LONGEST * 1.5) | (struck == 0);
count = ba.if(always, most, ba.if(silent, 0, heard)) : int : attached
with { attached(n) = attach(n, n : turns); };

// the output of a block that did not run is held: it is muted while the gong sleeps
gong = (count, count, push) : ondemand(turn) : *(count > 0);

process = gong : *(level) <: _, _;
