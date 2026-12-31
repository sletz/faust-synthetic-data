// Hum remover
// Takes the mains hum out of a recording: the 50 or 60 Hz of the power line
// and its harmonics, which is where most of the noise of a guitar pickup or of
// a ground loop lies. One narrow notch sits on each harmonic. All have the
// same width in hertz, hence a higher Q from one to the next: the hum is a set
// of thin lines, and 4 Hz around each take little from the music. Fine follows
// a mains that is not exactly on its frequency, or a tape that does not run at
// its speed; the error counts ten times on the tenth harmonic.
//
// Listen plays what is removed instead of what is left: turn it on, and move
// Width and Harmonics until only hum is heard. Test Hum adds a hum to the
// input, to try the program with a clean sound.
//
// Signal flow: input (+ test hum) -> notch at f -> notch at 2f -> ...
//              -> output, or input minus output
// Techniques: fi.notchw in a seq over the harmonics, si.interpolate to bring a
// notch in and out without a click, a filter bank and its complement by
// subtraction, one mono channel written once and used by par.

declare name "Hum Remover";
declare description "Mains hum remover: a narrow notch on each harmonic of 50 or 60 Hz, with a switch to hear what is removed";
declare category "effects/filters-and-eq";
declare tags "hum, notch, mains, 50 hz, 60 hz, restoration, noise removal, harmonics";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 20;   // harmonics at most: up to 1200 Hz

mains     = nentry("[0]Mains [style:menu{'50 Hz (Europe, Asia, Africa)':50;'60 Hz (Americas)':60}]", 50, 50, 60, 10);
fine      = hslider("[1]Fine [unit:Hz] [tooltip:how far the hum is from the frequency of the mains]", 0, -1, 1, 0.01) : si.smoo;
harmonics = hslider("[2]Harmonics", 12, 1, N, 1);
width     = hslider("[3]Width [unit:Hz] [tooltip:of each notch]", 4, 1, 20, 0.1) : si.smoo : max(1);
listen    = checkbox("[4]Listen [tooltip:to what is removed]") : si.smoo;
testLevel = hslider("[5]Test Hum [unit:dB] [tooltip:adds a hum to the input, nothing at -70 dB]", -70, -70, -12, 1);

f0 = mains + fine;

// the k-th notch, faded out when it is not used
notch(k) = _ <: _, fi.notchw(width, k * f0) : si.interpolate(k <= harmonics : si.smoo);
clean = seq(k, N, notch(k + 1));

// an uneven spectrum, as rectifiers and transformers give, exactly on the mains
testHum = sum(k, 9, os.osc(mains * (k + 1)) * ba.take(k + 1, shares)) * level
with {
    shares = (0.3, 0.5, 0.2, 0.15, 0.12, 0.1, 0.06, 0.05, 0.04);
    level = ba.db2linear(testLevel) * (testLevel > -70) : si.smoo;
};

// what is left and what is removed always add up to the input
channel = +(testHum) <: _, clean <: (!, _), - : si.interpolate(listen);

process = par(c, 2, channel);
