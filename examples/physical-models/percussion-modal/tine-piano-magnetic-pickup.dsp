// Tine electric piano with a magnetic pickup
// A steel tine is struck and swings in front of a magnet wound with a coil.
// The coil gives the speed at which the magnetic flux changes, and the flux
// depends on where the tip is: it is the largest when the tip is on the axis
// of the magnet and falls on both sides.
//
// Everything is in that curve. With the tine resting exactly on the axis, the
// flux passes twice by its maximum in each period: the fundamental is gone and
// the note sounds an octave higher. Moved aside, the tine stays on a slope and
// the fundamental comes back; a soft note is then almost a sine, and a loud
// one, which crosses the axis, growls. The setting of a real instrument is a
// screw that moves the tine by a fraction of a millimetre.
//
// Each partial of the tine is a vector that turns by a fixed angle and gets a
// little shorter on every sample:
//   (c, s) <- r * rotation(w) (c, s) + (force, 0)
// A rotation keeps the length, so the energy of a partial changes only with r
// and with the hammer, even when the frequency or the decay moves while it
// sounds. The displacement is s. A blow on a note that still rings adds to its
// movement, as it does on the instrument.
//
// Signal flow: gate -> felt pulse -> 3 turning vectors -> displacement
//              -> flux in front of the magnet -> its derivative -> level
// Techniques: resonators as rotations with two states in a ~ loop, the law of
// a sensor as a waveshaper, a derivative as a difference times ma.SR, ratios
// of a clamped bar taken from a list with ba.take.

declare name "Magnetic Tine Piano";
declare description "Struck tine made of turning vectors, heard by a magnetic pickup whose offset goes from a growl to the octave";
declare category "physical-models/percussion-modal";
declare tags "electric piano, tine, modal, pickup, magnet, rotation, coupled form, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 30, 2500, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

offset   = hslider("[0]Offset [unit:mm][tooltip:from the tine at rest to the axis of the magnet]", 0.8, 0, 3, 0.01) : si.smoo;
distance = hslider("[1]Distance [unit:mm][tooltip:from the tine to the magnet]", 1.5, 0.8, 5, 0.01) : si.smoo : max(0.8);
bell     = hslider("[2]Bell [tooltip:level of the upper partials]", 0.5, 0, 1, 0.01);
decay    = hslider("[3]Decay [unit:s]", 5, 0.5, 15, 0.01);

// a clamped bar: ratios of its modes, their share of the blow, their decay
ratios = (1, 6.267, 17.55);
shares = (1, 0.9, 0.7);
times  = (1, 0.25, 0.08);

// raised cosine of area 1, about 3 ms long, shorter for a loud note
struck = gate > gate';
age    = (+(1) : *(1 - struck)) ~ _;
width  = ma.SR * 0.0035 * (1.3 - 0.8 * gain) * (220 / freq) ^ 0.7;
hammer = (1 - cos(2 * ma.PI * age / width)) / width * (age < width) * started
with { started = max(struck) ~ _; };

// one partial: a vector turned by w and shortened by r on each sample
partial(f, t60) = turn ~ (_, _) : !, _
with {
    w = 2 * ma.PI * f / ma.SR;
    r = 0.001 ^ (1 / (t60 * ma.SR));
    turn(c, s, force) = r * (c * cos(w) - s * sin(w)) + force,
                        r * (s * cos(w) + c * sin(w));
};

ring = select2(gate > 0, 0.15, decay * (220 / freq) ^ 0.5);   // the damper falls at the release

mode(k) = partial(min(f, 0.45 * ma.SR), ring * ba.take(k + 1, times)) * level
with {
    f = freq * ba.take(k + 1, ratios);
    // the same push moves a fast partial less: its swing goes as 1 / f
    level = ba.take(k + 1, shares) / ba.take(k + 1, ratios) * (f < 0.45 * ma.SR)
          * ba.if(k > 0, 2 * bell, 1);
};

// displacement of the tip in mm: 2 mm for a loud note at 220 Hz
swing = 2.2 * gain ^ 1.5 * (220 / freq) ^ 0.2;
tip   = hammer <: par(k, 3, mode(k)) :> *(swing);

// flux through the coil, 1 on the axis: a pole seen from the distance d
flux(x) = (1 + (x / distance) ^ 2) ^ (-1.5);
// its change over a sample; the offset is the same on both sides of the
// difference, so that only the tine is heard and not the screw. Divided by the
// frequency, the level is the same at every pitch
coil(x) = (flux(x + offset) - flux(x' + offset)) * ma.SR / (2 * ma.PI * freq);

// the gain leaves room for chords: four loud notes stay below 1
process = coil(tip) : fi.dcblocker : *(0.155);
