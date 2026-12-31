// Ten-band graphic equalizer
// The octave graphic equalizer of studio racks and hi-fi systems: ten
// vertical faders at fixed frequencies an octave apart, from 31 Hz to
// 16 kHz, each one boosting or cutting its band by up to 12 dB. The bands
// are peaking filters in series; with every fader at 0 dB the equalizer
// is transparent.
//
// Signal flow: input -> band 31 Hz -> band 63 Hz -> ... -> band 16 kHz
//              -> output gain -> output (the same chain on both channels)
// Techniques: seq() builds the chain of ten bands from one definition
// indexed by i, the centre frequencies are computed (31.25 * 2^i) instead
// of listed, each band is fi.svf.bell (a state-variable peaking filter)
// with a Q of 1.41 (one octave wide), the faders are vsliders in an
// hgroup with their frequency in the label, par() makes it stereo.

declare name "Ten-Band Graphic EQ";
declare description "Stereo octave graphic equalizer with ten fixed bands from 31 Hz to 16 kHz";
declare category "effects/filters-and-eq";
declare tags "eq, equalizer, graphic, octave, bands, stereo, svf";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

nBands  = 10;
octaveQ = sqrt(2);   // a peak one octave wide between its half-gain points

// centre frequency of band i: 31.25, 62.5, 125 ... 16000 Hz
centre(i) = 31.25 * (2 ^ i);

// the fader of band i; the label prints its frequency. The order in brackets is
// compared as text: %2i pads it, or [9] would come after the [99] of the output
fader(i) = hgroup("Graphic EQ", vslider("[%2i]%f Hz [unit:dB]", 0, -12, 12, 0.1)) : si.smoo
with {
    f = int(centre(i) + 0.5);   // nearest integer for the label
};

band(i) = fi.svf.bell(centre(i), octaveQ, fader(i));

output = hgroup("Graphic EQ", vslider("[99]Output [unit:dB]", -1, -24, 6, 0.1)) : ba.db2linear : si.smoo;

channel = seq(i, nBands, band(i)) : *(output);

process = par(c, 2, channel);
