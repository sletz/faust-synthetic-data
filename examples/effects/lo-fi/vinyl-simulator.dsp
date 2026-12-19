// Vinyl record simulator
// Makes any stereo signal sound as if it were played from an old record:
// - wow: the turntable speed wavers once per revolution (33 1/3 rpm, about
//   0.56 Hz), with a slower random drift, which bends the pitch slightly;
// - wear: the frequency band narrows (rumble filter at the bottom, worn
//   treble at the top) and the stereo image gets narrower;
// - crackle: many tiny random clicks from dust, different on each side;
// - pops: rarer, louder and duller clicks from scratches;
// - hiss: the surface noise of the groove, pink and constant;
// - rumble: a low-frequency noise from the turntable motor and bearing.
// The clicks are random impulses: at each sample a uniform noise is compared
// with density / SR, so that on average "density" clicks happen per second;
// each impulse has a random amplitude and is shaped by a filter.
//
// Signal flow: (left, right) -> wow (modulated fractional delay) -> width
//   (mid/side) -> band limit -> + crackle + pops + hiss + rumble -> level
// Techniques: de.fdelay with os.osc and a smoothed noise for the wow;
// mid/side matrix for the width; fi.highpass/fi.lowpass; random triggers
// from no.multinoise (decorrelated noises), fi.resonbp to shape the clicks,
// no.pink_noise for the hiss; vgroup for the noises.

declare name "Vinyl Simulator";
declare description "Stereo old-record emulation: wow, worn band limit, narrow image, crackle, pops, hiss and rumble";
declare category "effects/lo-fi";
declare tags "vinyl, record, crackle, hiss, wow, rumble, lo-fi, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

wow     = hslider("[0]Wow [unit:%]", 30, 0, 100, 1) / 100 : si.smoo;
wear    = hslider("[1]Wear", 0.4, 0, 1, 0.01) : si.smoo;
width   = hslider("[2]Width", 0.7, 0, 1, 0.01) : si.smoo;
noises(x) = vgroup("[3]Noises", x);
crackle = noises(hslider("[0]Crackle [unit:/s]", 30, 0, 400, 1));
pops    = noises(hslider("[1]Pops [unit:/s]", 1, 0, 10, 0.1));
hiss    = noises(hslider("[2]Hiss [unit:dB]", -48, -80, -20, 0.1)) : ba.db2linear : si.smoo;
rumble  = noises(hslider("[3]Rumble [unit:dB]", -40, -80, -10, 0.1)) : ba.db2linear : si.smoo;
level   = hslider("[4]Level [unit:dB]", -3, -30, 0, 0.1) : ba.db2linear : si.smoo;

// Eight decorrelated uniform noises in [-1, 1]
rnd(i) = no.multinoise(8) : ba.selector(i, 8);

// Wow: a sine at the rotation rate plus a slow random drift, up to 2 ms deep
rpm = 100 / 3;
wowDelay = (1 + 0.6 * os.osc(rpm / 60) + 0.4 * drift) * wow * 0.002 * ma.SR + 4
with {
    // very slow filtered noise; the gain brings it near +-1 (at 44.1-48 kHz)
    drift = rnd(7) : fi.lowpass(1, 0.3) : *(300) : max(-1) : min(1);
};
wowStage = par(i, 2, de.fdelay(4096, wowDelay));

// Width: scale the side signal of a mid/side matrix
widthStage(l, r) = mid + side, mid - side
with {
    mid  = (l + r) / 2;
    side = (l - r) / 2 * width;
};

// Wear: narrower band as the record gets older
bandLimit = fi.highpass(2, 30 + 120 * wear) : fi.lowpass(2, 16000 - 11000 * wear);

// Random impulses: about "density" per second, random amplitude and sign
impulses(density, n) = ((rnd(n) + 1) / 2 < density / ma.SR) * rnd(n + 1);

crackleL = impulses(crackle, 0) : fi.resonbp(3500, 1.5, 0.5);
crackleR = impulses(crackle, 2) : fi.resonbp(3000, 1.5, 0.5);
popSound = impulses(pops, 4) : fi.lowpass(2, 700) : *(6);

hissNoise = no.pink_noise * hiss;
rumbleNoise = rnd(6) : fi.lowpass(2, 25) : *(rumble * 8);

surfaceNoise = crackleL + popSound + hissNoise + rumbleNoise,
               crackleR + popSound + hissNoise + rumbleNoise;

process = wowStage : widthStage : par(i, 2, bandLimit)
        : (_, _, surfaceNoise) : ro.interleave(2, 2) : +, +
        : par(i, 2, *(level));
