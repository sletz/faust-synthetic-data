// Bowed string
// A violin-like bowed string written from the primitives as a digital
// waveguide. The string is two delay lines carrying velocity waves: one from
// the bow to the nut, one from the bow to the bridge. Both ends reflect the
// waves with a sign inversion; the bridge also loses some high frequencies.
//
// At the bow, the string velocity is the sum of the two incoming waves. The
// difference between bow and string velocity sets the friction: when it is
// small the bow sticks to the string and most of it is injected back
// (reflection near 1); when it is large the string slips and little is
// injected. This "bow table" is the nonlinearity that keeps the Helmholtz
// motion (stick-slip sawtooth) alive for as long as the bow moves. More bow
// pressure widens the sticking region. Its width is a share of the bow speed: a
// fixed one holds the string stuck, silent, as soon as the bow is slow.
//
// Signal flow: bow velocity -> junction(bow table) <-> nut delay / bridge
//              delay -> bridge filter -> body resonances -> out
// Techniques: a two-signal recursion (~ with two buses), de.fdelay for the
// two string segments with a movable bow position, a friction curve written
// as an expression, fi.resonbp for the body, en.asr for the bow speed.
// After the bowed-string waveguide of J. O. Smith (Physical Audio Signal
// Processing, "Bowed Strings") and McIntyre, Schumacher and Woodhouse (1983).

declare name "Bowed String";
declare description "Waveguide bowed string with a friction bow table, movable bow and violin-like body";
declare category "physical-models/strings";
declare tags "bowed string, violin, waveguide, friction, stick-slip, nonlinear, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.2";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 330, 100, 1500, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

pressure = hslider("[0]Bow pressure", 0.5, 0, 1, 0.01) : si.smoo;
bowPos   = hslider("[1]Bow position", 0.12, 0.05, 0.4, 0.01) : si.smoo;
attack   = hslider("[2]Bow attack [unit:s]", 0.08, 0.005, 1, 0.001);
vibRate  = hslider("[3]Vibrato rate [unit:Hz]", 5.5, 3, 8, 0.01);
vibDepth = hslider("[4]Vibrato depth [unit:cents]", 10, 0, 50, 0.1);

// bow speed: rises while the gate is held, falls when it is released
bowSpeed    = 0.03 + 0.1 * gain;
bowVelocity = en.asr(attack, 1, 0.08, gate) * bowSpeed;

// pitch with a vibrato that starts after the attack
vibrato = os.osc(vibRate) * vibDepth * en.asr(0.6, 1, 0.1, gate);
f = freq * 2 ^ (vibrato / 1200);

// each delay line holds the round trip of its segment (bow -> end -> bow);
// the two together make one period, minus the delay of the bridge filter. Under four
// samples, on a high note bowed near the nut, the string is silent or plays an octave above
loopLen   = ma.SR / f - filterDelay;
nutLen    = max(4, loopLen * bowPos);
bridgeLen = loopLen - nutLen;
maxLen = 2048;

// friction: reflection close to 1 when sticking, small when slipping. dv / bowSpeed
// is 1 on a string at rest; with a slope under 0.35 the bow never lets go
bowTable(dv) = 0.97 * exp(0 - (dv / bowSpeed * slope) ^ 2)
with { slope = 0.6 - 0.2 * pressure; };

// losses at the bridge: gain below one and a gentle low-pass
// (a one-pole low-pass; its phase delay at the note is subtracted from the
// loop so that the pitch stays exact)
lossPole = 0.3;
w = 2 * ma.PI * f / ma.SR;
filterDelay = atan2(lossPole * sin(w), 1 - lossPole * cos(w)) / w;
bridgeFilter = *(0.96 * (1 - lossPole)) : (+ ~ *(lossPole));

// the junction: inputs are the waves just written into each segment
// (one sample ago, through ~); outputs are the new waves and the audio
junction(toNut, toBridge) = bridgeRefl + inject, nutRefl + inject, bridgeOut
with {
    nutOut    = toNut : de.fdelay(maxLen, nutLen - 1);
    bridgeOut = toBridge : de.fdelay(maxLen, bridgeLen - 1);
    nutRefl    = 0 - nutOut;
    bridgeRefl = 0 - (bridgeOut : bridgeFilter);
    dv = bowVelocity - (nutRefl + bridgeRefl);
    inject = dv * bowTable(dv);
};

string = junction ~ (_, _) : !, !, _;

// a few broad resonances of a wooden body, plus the direct sound
body = _ <: *(0.3), fi.resonbp(280, 6, 0.5), fi.resonbp(460, 8, 0.4),
            fi.resonbp(2900, 2, 0.3) :> fi.dcblocker;

// the gain leaves room for chords: four loud notes stay below 1
process = string : body : *(0.22);
