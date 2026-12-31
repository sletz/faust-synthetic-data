// Stick-slip bowed string with hysteresis
// A bowed string whose friction is solved exactly on every sample. The string
// is two delay lines of velocity waves, from the bow to the nut and back and
// from the bow to the bridge and back. Without friction, the string under the
// bow would move at the sum of the two returning waves. The bow adds a force,
// and two conditions decide it together:
//   the string: its speed under the bow changes in proportion to the force;
//   the friction: while the string sticks to the bow, any force up to
//   N * MU_S; while it slips, a force that falls from N * MU_S to N * MU_D as
//   the slip speed grows.
// The falling curve makes the second condition a quadratic equation (the
// graph of Friedlander, 1953). For some speeds it has a sticking and a
// slipping solution at once: the string then stays in the state it was in.
// This memory, the hysteresis, is what a friction curve read as a function
// of the speed alone (see bowed-string.dsp) leaves out; it makes the string
// go slightly flat when the bow is pressed.
//
// A bow force too light or too heavy gives no steady tone. The two limits of
// Schelleng (1973) depend on the bow speed and position, so the Pressure
// control moves between them, on a logarithmic scale, rather than in newtons.
// With the default controls the string sticks for 0.9 of each period and slips
// once, for the 0.1 that the bow position gives: the motion that Helmholtz
// saw. With a lighter bow, or away from the bridge, it slips twice or more.
//
// Signal flow: bow speed -> junction (friction, solved) <-> nut line / bridge
//              line -> bridge loss -> force at the bridge -> body -> out
// Techniques: a recursion on three signals (two waves and the state, stuck
// or not), a quadratic solved in closed form, select2 for the hysteresis,
// de.fdelay, a loop length corrected for the delay of the loss filter.
// All speeds are relative; forces are divided by twice the wave impedance.
// After J. O. Smith, "Physical Audio Signal Processing" (bowed strings), and
// McIntyre, Schumacher and Woodhouse (1983).

declare name "Stick-Slip String";
declare description "Bowed string with an exact stick-slip friction solution, hysteresis, and a bow force kept between Schelleng's limits";
declare category "physical-models/strings";
declare tags "bowed string, violin, waveguide, friction, stick-slip, hysteresis, schelleng, friedlander, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 294, 100, 1500, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

pressure = hslider("[0]Pressure [tooltip:0 the lightest force that holds a tone, 1 the heaviest]", 0.5, 0, 1, 0.01) : si.smoo;
position = hslider("[1]Bow position [tooltip:distance from the bridge, as a fraction of the string]", 0.1, 0.04, 0.3, 0.001) : si.smoo : max(0.04);
attack   = hslider("[2]Attack [unit:s]", 0.05, 0.005, 1, 0.001);
hair     = hslider("[3]Bow noise", 0.2, 0, 1, 0.01) : si.smoo;

// friction: static and dynamic coefficients, and the slip speed at which the
// friction has fallen half of the way from one to the other
MU_S = 0.9;
MU_D = 0.25;
V0   = 0.08;
DMU  = MU_S - MU_D;

// bow speed: the bow stops on the string at the end of the note and, since
// the force follows the speed, leaves it free to ring
bowSpeed = en.asr(attack, 1, 0.06, gate) * (0.15 + 0.6 * gain);

// Schelleng's limits for this speed and position, in units of 2 Z. LOSS stands
// for the wave impedance over the resistance of the bridge; its value was set
// by measure, so that the lightest force still gives one slip per period
LOSS = 0.1;
heaviest = 0.85 * bowSpeed / (position * DMU);        // a little below the limit
lightest = LOSS * bowSpeed / (4 * position * position * DMU);
force = lightest * pow(heaviest / max(1e-9, lightest), pressure) * (1 + 0.3 * hair * no.noise);

// losses: a gain below one and a one-pole low-pass at the bridge, whose phase
// delay at the note is taken off the string length
MAXDELAY = 4096;
POLE = 0.2;
w = 2 * ma.PI * freq / ma.SR;
filterDelay = atan2(POLE * sin(w), 1 - POLE * cos(w)) / w;
period = ma.SR / freq - filterDelay;
loss = *(0.995 * (1 - POLE)) : + ~ *(POLE);

// Friction. e is the bow speed minus the speed the string would have without
// the bow, n the bow force, held is 1 if the string was sticking. With a slip
// speed s, the force is f(s) = n * (MU_D + DMU * V0 / (V0 + s)) and the string
// follows s = |e| - f(s): a quadratic, of which the larger root is the stable
// one. Returns the force and the new state.
friction(n, held, e) = impulse, sticks
with {
    m = abs(e);
    grips = m <= n * MU_S;                       // sticking is possible
    c = m - n * MU_D;
    d = (V0 + c) * (V0 + c) - 4 * n * DMU * V0;
    root = (c - V0 + sqrt(max(0, d))) / 2;
    slides = (d >= 0) & (root > 0);              // slipping is possible
    sticks = select2(held > 0, 1 - slides, grips);   // both: keep the state
    s = max(0, root);
    pull = n * (MU_D + DMU * V0 / (V0 + s));
    impulse = select2(sticks, ma.signum(e) * min(pull, m), e);
};

// one sample: the waves written into the two lines on the previous sample and
// the previous state come in, the new ones go out
junction(toNut, toBridge, held) = bridgeBack + f, nutBack + f, sticks
with {
    nutBack    = 0 - (toNut : de.fdelay(MAXDELAY, period * (1 - position) - 1));
    bridgeBack = 0 - (toBridge : de.fdelay(MAXDELAY, period * position - 1) : loss);
    contact = friction(force, held, bowSpeed - (nutBack + bridgeBack));
    f = contact : _, !;
    sticks = contact : !, _;
};

string = junction ~ (_, _, _);
bridgeWave = string : !, _, !;
sticking   = string : !, !, _;      // 1 while the string follows the bow

// a small wooden body: an air resonance, two groups of plate modes, a broad
// presence region
body = fi.dcblocker <: *(0.25), fi.resonbp(275, 9, 0.6), fi.resonbp(460, 12, 0.7),
                       fi.resonbp(540, 14, 0.5), fi.resonbp(2700, 1.6, 0.5) :> _;

// the gain leaves room for chords: four loud notes stay below 1
process = bridgeWave : body : *(0.016) <: _, _;
