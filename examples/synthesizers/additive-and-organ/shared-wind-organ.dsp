// Organ whose pipes share the wind
// In a pipe organ all the notes breathe from one chest. A C2 that opens takes
// as much wind as eleven C4: the pressure falls, the notes that are held go
// flat and softer, the wind in the trunk speeds up, the pressure comes back, goes
// too far and swings. Organists call it living wind. Eight copies of a voice cannot
// do it: this is one program for the whole organ, without [nvoices:N].
//
// The wind is a circuit of two states:
// - the chest is a spring of air: its pressure P rises when more comes in than
//   goes out,       V / (RHO c^2) dP/dt = Q - area * sqrt(2 P / RHO)
// - the trunk is a mass of air: its flow Q is pushed by the bellows, which weights
//   keep at 700 Pa, RHO * LENGTH / section * dQ/dt = 700 - P - losses
// They resonate, at 5.5 Hz with a trunk of 14 cm and at 2.8 Hz with 7 cm. When the
// left hand plays its octave, the G4 of the held chord goes down by 5 cents and 1 dB
// with 14 cm, by 11 cents and 2 dB with 7 cm, by 2 cents with 40 cm.
// The tremulant is a valve that lets wind out of the chest 5 or 6 times
// per second: pitch, loudness and brightness move together.
//
// The pipes are sums of five sines. How they follow the pressure was measured on
// organ-flue-pipe.dsp, which computes the air jet: 13 cents when the pressure
// doubles at C4, more for higher notes; the fundamental goes with the square root
// of the pressure, the second and fourth harmonics with its square or faster.
//
// Signal flow: keys -> area of the open valves -> chest <-> trunk <- bellows
//              keys and pressure of the chest -> 26 pipes -> two sides
// Techniques: two coupled integrators in one recursion, a sum over the keys that
// goes back into the sound of each key, bits read with >> and &, sum over keys and
// harmonics, a bargraph kept with attach.
// The wind model is the usual one of a resonator (Helmholtz) with a flow that goes as
// the square root of the pressure (Bernoulli).

declare name "Shared Wind Organ";
declare description "Pipe organ with one wind chest for all the notes: a bass note makes the held chord sag and swing";
declare category "synthesizers/additive-and-organ";
declare tags "organ, wind, bellows, tremulant, additive, coupled voices, pressure, bitmask";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

right = nentry("h:[0]Keys/[0]Right hand [style:menu{'Off':0;'Major':145;'Minor':137;'Fourths':1057;'One note':128}]", 145, 0, 8191, 1);
left  = nentry("h:[0]Keys/[1]Left hand [style:menu{'Off':0;'C':1;'Octave':4097;'Fifth':129;'G':128}]", 4097, 0, 8191, 1);
pulse = hslider("h:[0]Keys/[2]Left hand repeats [unit:Hz][tooltip:0: it holds its notes]", 0.6, 0, 4, 0.01);
trunk = hslider("h:[1]Wind/[0]Trunk diameter [unit:cm]", 14, 6, 40, 0.1) / 100 : si.smooth(ba.tau2pole(0.05)) : max(0.06);
shake = checkbox("h:[1]Wind/[1]Tremulant") : si.smooth(ba.tau2pole(0.2));
speed = hslider("h:[1]Wind/[2]Tremulant rate [unit:Hz]", 5.5, 2, 9, 0.1);
meter = vbargraph("h:[1]Wind/[3]Pressure [unit:Pa]", 0, 1200);
level = hslider("[2]Level [unit:dB]", -12, -40, 6, 0.1) : ba.db2linear : si.smoo;

RHO = 1.2;  C = 343;                // density of the air and speed of sound
BELLOWS = 700;                      // Pa
VOLUME  = 0.5;                      // m3, of the chest
LENGTH  = 3;                        // m, of the trunk
GIVE    = 1500;                     // Pa that the bellows lose for each m3/s

// --- the keys: 0 to 12 for the left hand from C2, 13 to 25 for the right from C4
KEYS = 26;
pitch(k) = ba.midikey2hz(ba.if(k < 13, 36 + k, 47 + k));
down(k) = ba.if(k < 13, bit(left, k) * beat, bit(right, k - 13))
with {
    bit(mask, n) = (int(mask) >> n) & 1;
    beat = (pulse == 0) | (os.lf_rawsaw(ma.SR / max(0.01, pulse)) < 0.6 * ma.SR / max(0.01, pulse));
};
valve(k) = down(k) : si.smooth(ba.tau2pole(0.008));

// the flue of a pipe, in m2, as in organ-flue-pipe.dsp
flue(f) = width * 0.22 / f * 0.4 * sqrt(2 * BELLOWS / RHO) / 12
with { width = ma.PI / 2 * 0.0778 * 2 ^ (0 - 12 / 16 * ma.log2(f / 65.406)); };
leak  = shake * 0.0003 * max(0, os.osc(speed));
open  = sum(k, KEYS, valve(k) * flue(pitch(k))) + leak;

// --- the wind: p is the pressure of the chest above that of the bellows
pressure = (wind ~ (_, _) : +(BELLOWS), !) : max(1)
with {
    wind(p, q) = p + (newQ - open * sqrt(2 * max(0, BELLOWS + p) / RHO)) / (spring * ma.SR), newQ
    with { newQ = q + (0 - p - GIVE * q - losses * q * abs(q)) / (mass * ma.SR); };
    section = ma.PI / 4 * trunk * trunk;
    spring  = VOLUME / (RHO * C * C);
    mass    = RHO * LENGTH / section;
    losses  = 0.5 * RHO / (section * section) * (1.5 + 0.02 * LENGTH / trunk);   // bends, friction
};
ratio = pressure / BELLOWS;

// --- a pipe: 38 periods to speak, whatever the note
pipe(k) = down(k) : si.smooth(ba.tau2pole(38 / 3 / f)) : *(sum(n, 5, partial(n + 1)))
with {
    f = pitch(k);
    partial(n) = os.osc(n * f * ba.cent2ratio(bent)) * ba.take(n, (1, 0.45, 0.28, 0.13, 0.05))
               * ratio ^ ba.take(n, (0.5, 2.5, 0.6, 1.9, 0.4));
    bent = 13 * (f / 261.63) ^ 0.4 * ma.log2(ratio);
};

// even keys on one side, odd keys on the other, as the pipes stand in many organs
side(s) = sum(k, KEYS, pipe(k) * ba.if(k % 2 == s, 0.8, 0.3));

process = side(0), side(1) : par(i, 2, *(0.4 * level)) : attach(_, pressure : meter), _;
