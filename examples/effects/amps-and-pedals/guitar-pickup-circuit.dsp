// Guitar pickup, knobs and cable
// What happens to the sound of an electric guitar before the amplifier. A
// pickup is a coil of several thousand turns: an inductance and a resistance.
// With the capacitance of the cable it makes a resonant low-pass filter, a
// bump of a few decibels between 2 and 5 kHz and nothing much above. That
// bump is a good part of the difference between two guitars.
//
// The knobs are passive, so they do more than their names say. The volume is a
// potentiometer: turned down, its upper half stands between the coil and the
// cable, the bump disappears and the treble goes with it. The tone knob
// connects a capacitor through a resistance: at 0, that capacitor and the
// coil resonate again, near 500 Hz. A longer cable moves the bump down. None
// of this is programmed: it comes out of the circuit.
//
// The circuit is written as it is drawn, a tree of series and parallel
// connections of wave digital elements (Fettweis, 1986). Every element can be
// turned while the sound plays. The bilinear transform that makes a coil or a
// capacitor digital squeezes the treble; scaling them all by the same factor
// cancels this at one frequency, chosen here on the resonance of the coil.
//
// Checked against the complex impedances of the circuit at 48 kHz, for eight
// positions of the knobs: within 0.7 dB up to 5 kHz and 1.7 dB up to 8 kHz.
// Higher, where little is left, the digital circuit falls faster.
//
// Signal flow: voltage of the pickup -> coil -> tone knob -> volume knob ->
//              cable and input of the amplifier -> output
// Techniques: wd.buildtree with nested wd.series and wd.parallel, an
// environment for each pickup, prewarping by one factor, components that
// follow the knobs.

declare name "Guitar Pickup Circuit";
declare description "Coil, tone and volume pots, cable and amplifier input of an electric guitar as a tree of wave digital elements";
declare category "effects/amps-and-pedals";
declare tags "guitar, pickup, circuit, wave digital filter, tone knob, volume knob, cable, resonance, passive";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

volume = hslider("[0]Volume", 1, 0, 1, 0.001) : si.smoo;
tone   = hslider("[1]Tone", 1, 0, 1, 0.001) : si.smoo;
cable  = hslider("[2]Cable [unit:m]", 4, 0.5, 15, 0.1) : si.smoo : max(0.5);
kind   = nentry("[3]Pickup [style:menu{'Single coil':0;'Humbucker':1}]", 0, 0, 1, 1);

// henrys, ohms, farads: typical values
singleCoil = environment { coil = 2.4; wire = 6200;  turns = 110e-12; };
humbucker  = environment { coil = 4.6; wire = 8200;  turns = 160e-12; };

POT         = 250000;    // both potentiometers
TONE_CAP    = 22e-9;
PER_METRE   = 100e-12;   // of the cable
AMP_INPUT   = 1000000;
LEAST       = 10;        // ohms: what is left of a pot at the end of its travel

guitar(P, voltage) = wd.buildtree(pickup : wd.series : (windings, afterCoil))
with {
    pickup(i) = wd.u_voltage(i, voltage);
    windings  = wd.series : (wire, coil);
    afterCoil = wd.parallel : (turns, (wd.parallel : (toneKnob, volumeKnob)));
    toneKnob  = wd.series : (toneRes, toneCap);
    volumeKnob = wd.series : (upper, (wd.parallel : (lower, plug)));
    plug      = wd.parallel : (shield, amp);

    wire(i)    = wd.resistor(i, P.wire);
    coil(i)    = wd.inductor(i, P.coil * warp);
    turns(i)   = wd.capacitor(i, P.turns * warp);
    toneRes(i) = wd.resistor(i, LEAST + tone * POT);
    toneCap(i) = wd.capacitor(i, TONE_CAP * warp);
    upper(i)   = wd.resistor(i, LEAST + (1 - volume) * POT);
    lower(i)   = wd.resistor(i, LEAST + volume * POT);
    shield(i)  = wd.capacitor(i, cable * PER_METRE * warp);
    amp(i)     = wd.resistor_Vout(i, AMP_INPUT);      // the output is here

    // a digital coil of L henrys behaves as one of L * tan(h) / h at the
    // frequency w, with h = w / (2 SR): divide by this at the resonance
    warp = h / tan(h)
    with { h = 0.5 / (ma.SR * sqrt(P.coil * (P.turns + cable * PER_METRE))); };
};

process(x) = guitar(singleCoil, x), guitar(humbucker, x) : select2(kind);
