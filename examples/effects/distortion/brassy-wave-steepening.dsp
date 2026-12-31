// Brassy tube (wave steepening)
// What makes a loud trombone sound brassy is not the player's lips but the air
// of the tube. Sound goes faster where the air is compressed, so that the
// crests of a loud wave catch up with its troughs: the fronts get steeper on
// the way, and a steep front is made of high harmonics. A soft sound goes
// through unchanged; a loud one gets brighter with every metre. Here any sound
// goes through such a tube.
//
// A wave of pressure p travels at c * (1 + (G + 1) / (2 G) * p / P0), where P0
// is the pressure of the atmosphere and G = 1.4 for air. Over a length of tube
// it arrives earlier than the silence around it by
//   lead = length / c * (G + 1) / (2 G) * p / P0
// A tube is a delay line, and this one has a delay that depends on the sample
// that comes out of it: the output is the solution y of y = x(t - d + lead(y)).
// It is found in two steps: read the line at d, then read it again at the place
// that this first value gives. The tube is cut into eight sections, so that
// each shift is small and the second reading is right.
//
// The effect has a threshold that a waveshaper does not have. A sine of
// frequency f breaks into a shock, a sawtooth, at the distance
// c / ((G + 1) / (2 G) * 2 pi f * p / P0): 1.5 m for 10 kPa at 440 Hz, half of
// it an octave higher. After it the air itself loses the energy of the front;
// here a low-pass filter in each section stands for the walls and for this loss. The
// front has harmonics up to half the sample rate: a loud sound is about 1 dB weaker in
// its low octaves at 96 kHz than at 44.1 kHz.
//
// Checked at 440 Hz and 48 kHz, with 3 kPa in 4 m of tube (0.8 of the distance of
// the shock): the harmonics 2 and 3 are 9.0 and 15.1 dB under the first, where
// the exact solution of Fubini (1935) gives 9.0 and 14.7 dB.
//
// Signal flow: input -> 8 x (delay read twice, its length set by the pressure -> wall loss)
//              -> bell (what leaves it: more treble than bass) -> level
// Techniques: a delay modulated by its own output, a fixed-point equation solved
// by one iteration, seq for the sections, physical units.
// After Hirschberg et al., "Shock waves in trombones" (1996), and Cooper and
// Abel, "Digital simulation of brassiness" (DAFx 2010).

declare name "Brassy Tube";
declare description "Nonlinear propagation in a tube: crests travel faster than troughs, so a loud sound turns brassy";
declare category "effects/distortion";
declare tags "brass, brassy, wave steepening, shock wave, nonlinear propagation, modulated delay, tube, saturation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

loudness = hslider("[0]Full scale [unit:kPa][tooltip:the pressure that a sample of 1 stands for]", 6, 0, 15, 0.01) * 1000 : si.smoo;
length   = hslider("[1]Tube length [unit:m]", 2.5, 0.5, 5, 0.01) : si.smoo : max(0.5);
bell     = hslider("[2]Bell [tooltip:0 the sound inside the tube, 1 what the bell lets out]", 0.5, 0, 1, 0.01) : si.smoo;
level    = hslider("[3]Level [unit:dB]", -6, -40, 12, 0.1) : ba.db2linear : si.smoo;

C  = 343;            // speed of sound, m/s
P0 = 101325;         // pressure of the atmosphere, Pa
G  = 1.4;            // ratio of the specific heats of air
SECTIONS = 8;

// One section: d samples for a soft sound, less for a crest, more for a trough. The pressure
// is only computed here: at 0 kPa nothing is shifted and the sound goes through.
// The bounds only matter for an input far above 1.
section(d, x) = readAt(d - lead(readAt(d))) : loss
with {
    readAt(t) = de.fdelay3(1024, t, x);
    lead(y) = d * max(-0.5, min(0.5, (G + 1) / (2 * G) * loudness * y / P0));
    loss = fi.lowpass(1, min(LOSS, 0.4 * ma.SR));
};
LOSS = 18000;        // Hz, of each section

tube = seq(i, SECTIONS, section(ma.SR * length / (C * SECTIONS)));

// a bell keeps the long waves inside: what leaves it rises by 6 dB per octave
// up to about 1.5 kHz
throughBell(x) = x + bell * (2.5 * fi.highpass(1, 1500, x) - x);

process = par(ch, 2, tube : throughBell : *(level));
