// Organ flue pipe
// A flute without a player. The key opens a valve, the wind fills the foot of the
// pipe, and a flat jet of air comes out of the flue, crosses the mouth and
// meets the upper lip. The air that moves in the mouth bends the jet at its start; the
// bend grows and travels at 0.4 times the speed of the jet, and sends it by turns
// inside and outside the pipe. The pipe answers at its resonances.
//
// The note starts by itself, and slowly: this is the speech of the pipe. While
// the pressure rises in the foot the jet is slow, and the time that it takes to
// cross the mouth goes down from very long to about 0.22 period, where it helps the
// first mode most. The sound then grows out of the turbulence by the same number
// of dB in each period, and the harmonics come when the jet has nowhere further to
// go (the tanh). At C3 the bourdon takes 0.13 s, the principal 0.27 s and the
// narrow gamba 0.40 s. A key played harder opens its valve faster, as on a
// tracker organ; it does not play louder. The chiff of a real pipe, high modes that
// speak before the note, needs more than this model.
//
// Everything is computed from the note and from the wind, in SI units:
// - the radius, which is halved every 16 semitones and not every 12: the pipes of a
//   rank do not have the same shape, and the trebles would be too thin;
// - the height of the mouth, chosen by the voicer for the delay above at 700 Pa;
// - the open end: the one-pole low-pass at c / (2 pi a) loses what a tube of
//   radius a radiates, and its delay is that of a tube longer by a / 2;
// - the mouth: a mass of air, moved by the pipe and by the jet, and slowed by
//   the eddies that a strong flow makes at the lip.
// The pipe is cut for the exact phase of these filters. The jet then raises the
// note by up to 40 cents: `pull`, fitted on the program, takes them off. More wind raises
// it further: C4 is 16 cents flat at 300 Pa and 6 cents sharp at 1000 Pa, where the
// second harmonic is as strong as the first; at 1500 Pa it jumps to the octave.
//
// The output is the pressure in Pa at one metre from the mouth. The open end
// radiates too, from further away.
//
// Signal flow: key -> wind in the foot -> speed of the jet
//              flow in the mouth -> jet delay -> tanh at the lip -> mouth <-> pipe
// Techniques: a recursion on two signals, a delay that follows the pressure, a
// mass solved by the trapezoidal rule (alone, it would be an all-pass filter: backward
// Euler takes energy from the second harmonic), stops as environments, the phase of a filter subtracted from the delay line.
// After Verge, Hirschberg and Causse, "Sound production in recorderlike
// instruments. II" (1997), and Fletcher and Rossing, "The Physics of
// Musical Instruments".

declare name "Organ Flue Pipe";
declare description "Organ pipe from its physics: wind in the foot, jet with a pressure-dependent delay, mouth, open or stopped pipe";
declare category "physical-models/winds-and-brass";
declare tags "organ, flue pipe, jet, speech, wind pressure, waveguide, principal, bourdon, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 261.63, 65, 2100, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

// read when the key goes down: nobody changes a pipe that sounds
stop  = nentry("[0]Stop [style:menu{'Principal':0;'Flute':1;'Gamba':2;'Bourdon':3}]", 0, 0, 3, 1)
      : ba.sAndH(gate > gate');
wind  = hslider("[1]Wind [unit:Pa]", 700, 250, 1500, 1) : si.smoo : max(1);
hiss  = hslider("[2]Turbulence", 0.05, 0, 0.5, 0.001) : si.smoo;
level = hslider("[3]Level [unit:dB]", -10, -40, 10, 0.1) : ba.db2linear : si.smoo;

RHO = 1.2;                                  // density of the air, kg/m3
C   = 343;                                  // speed of sound, m/s

// --- the stops. scale: wider (+) or narrower (-) by so many semitones; lip: its
// place across the jet, 0 in the middle: only then are the even harmonics weak
principal = environment { stopped = 0; scale = -2; lip = 0.3; };
flute     = principal[scale = 4; lip = 0.1;];
gamba     = principal[scale = -9; lip = 0.5;];
bourdon   = principal[stopped = 1; scale = 0;];
chosen(get) = get(principal), get(flute), get(gamba), get(bourdon) : ba.selectn(4, stop);
stopped = chosen(\(s).(s.stopped));
scale   = chosen(\(s).(s.scale));
lip     = chosen(\(s).(s.lip));

// --- the pipe and its mouth, in metres. A stopped pipe is half as long.
halves = 2 - stopped;                       // half periods for one round trip
a      = 0.0778 * 2 ^ ((scale - 12 * ma.log2(freq / 65.406)) / 16);     // radius
len    = C / (4 * freq) * halves;
width  = ma.PI / 2 * a;                     // of the mouth: a quarter of the way round
speed(p) = sqrt(2 * p / RHO);               // Bernoulli
height = 0.22 / freq * 0.4 * speed(700);
slit   = height / 12;                       // thickness of the jet
Z      = RHO * C / (ma.PI * a * a);         // impedance of the pipe

// --- the jet
foot = wind * gate : si.smooth(ba.tau2pole(0.005 + 0.03 * (1 - gain))) : max(1);
u = speed(foot);
blur = 60 * slit / (2 * ma.PI * u);        // s: short waves do not grow on a thick jet
crossing = max(2, min(8000, (height / (0.4 * u) - blur) * ma.SR));
GROWTH = 25;                                // of the bend, over the whole mouth
turbulence = hiss * sqrt(ma.SR / 48000) * no.noise : si.smooth(ba.tau2pole(slit / u));

// --- the mouth: masses in samples (the time that sound takes to cross them)
moving = 2.3 * a * a / sqrt(width * height) * ma.SR / C;
pushed = 4 / ma.PI * sqrt(2 * slit * height) * ma.PI * a * a / (width * height) * ma.SR / C;
eddies = 0.5 * RHO / (0.6 * Z * width * height) ^ 2;

// --- the tuning: what the end and the mouth take from the round trip
w = 2 * ma.PI * freq * ba.cent2ratio(0 - pull) / ma.SR;
pull = (4.7 + 4 * octave + 0.3 * octave * octave + 0.6 * scale) * (1 + stopped)    // cents
with { octave = ma.log2(freq / 261.63); };
pole = exp(-C / (a * ma.SR));
endLag = atan2(pole * sin(w), 1 - pole * cos(w));
mouthLag = 2 * atan(2 * moving * tan(w / 2));
round_trip = (ma.PI * halves - endLag - mouthLag) / w;
walls = exp(-0.0052 * halves / (a * sqrt(freq)));        // friction and heat
endSign = 2 * stopped - 1;                  // an open end inverts the wave

// q: flow in the mouth, sent: wave that enters the pipe; both are pressures (flow * Z)
pipe = loop ~ (_, _) : !, !, _, _
with {
    loop(q, sent) = newQ, newQ + back, newQ - q, (arriving - back : slope)
    with {
        arriving = sent : de.fdelay3(8192, round_trip - 1);
        back = endSign * walls * (arriving : si.smooth(pole));
        bend = q / (Z * width * height) : de.fdelay3(8192, crossing - 1) : si.smooth(ba.tau2pole(blur));
        inside = 0.5 * (1 + ma.tanh(2.5 * GROWTH * bend / u + turbulence - lip));
        jet = Z * width * slit * u * inside;
        force = pushed * (jet - jet') - 2 * back - eddies * abs(q) * q;
        newQ = ((moving - 0.5) * q + 0.5 * (force + force')) / (moving + 0.5);
    };
    slope(x) = x - x';
};

// a source radiates the slope of its flow; a stopped end radiates nothing
radiated(mouth, end) = (mouth + (1 - stopped) * (end : de.fdelay(4096, (far - 1) / C * ma.SR)) / far)
                     * ma.SR / Z * RHO / (4 * ma.PI)
with { far = sqrt(1 + len * len); };
// a voicer gives more wind to the small pipes, for the rank to be even
even = (freq / 261.63) ^ 0.6;

process = pipe : radiated : *(even * level);
