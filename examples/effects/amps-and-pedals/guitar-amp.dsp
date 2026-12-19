// Guitar amplifier and cabinet
// A complete guitar amp chain in the usual order of a tube amplifier:
// 1. Preamp: two triode-like gain stages. Each one is an asymmetric
//    saturation (even harmonics) followed by a coupling capacitor (a
//    high-pass) that removes the DC and tightens the bass. A bright switch
//    boosts the treble before the first stage, like a bright capacitor.
// 2. Tone stack: bass, middle and treble controls, here as a low shelf, a
//    peaking band and a high shelf around the frequencies of a passive stack.
// 3. Power amp: a symmetric push-pull saturation driven by the master volume.
//    "Sag" imitates a tube rectifier: when the amp plays loud, the supply
//    voltage drops, the gain sinks for a moment and the attack is compressed.
//    It is modelled by an envelope follower that turns the drive down.
//    A presence control boosts the upper mids after it.
// 4. Cabinet: a 4x12-like speaker response with a low resonance, a mid scoop,
//    an upper-mid bump and a steep roll-off above 5 kHz (filters, no impulse
//    response file).
//
// Signal flow: input -> bright -> stage 1 -> stage 2 -> tone stack
//   -> sag-controlled power amp -> presence -> cabinet -> output level
// Techniques: fi.highpass/fi.lowpass Butterworth sections, fi.lowshelf,
// fi.peak_eq and fi.highshelf for the EQ, an.amp_follower_ar for the sag,
// ma.tanh and exp for the saturations, hgroup/vgroup for the panel.

declare name "Guitar Amp";
declare description "Guitar amp chain: two preamp stages, tone stack, power amp with sag, presence and cabinet filter";
declare category "effects/amps-and-pedals";
declare tags "amp, guitar, preamp, tone stack, power amp, sag, cabinet, tube";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

pre(x)   = hgroup("[0]Preamp", x);
stack(x) = hgroup("[1]Tone stack", x);
power(x) = hgroup("[2]Power amp", x);

gain     = pre(hslider("[0]Gain [unit:dB]", 24, 0, 48, 0.1)) : ba.db2linear : si.smoo;
bright   = pre(checkbox("[1]Bright"));
bass     = stack(hslider("[0]Bass [unit:dB]", 2, -12, 12, 0.1)) : si.smoo;
middle   = stack(hslider("[1]Middle [unit:dB]", -2, -12, 12, 0.1)) : si.smoo;
treble   = stack(hslider("[2]Treble [unit:dB]", 3, -12, 12, 0.1)) : si.smoo;
master   = power(hslider("[0]Master [unit:dB]", 6, -12, 24, 0.1)) : ba.db2linear : si.smoo;
sag      = power(hslider("[1]Sag", 0.5, 0, 1, 0.01)) : si.smoo;
presence = power(hslider("[2]Presence [unit:dB]", 3, 0, 9, 0.1)) : si.smoo;
cabinet  = checkbox("[3]Cabinet off");
level    = hslider("[4]Output [unit:dB]", -8, -40, 0, 0.1) : ba.db2linear : si.smoo;

// Asymmetric triode curve, slope 1 at 0, limits +1 and -1.6, silent at 0
// (each branch only sees its own half, so that exp never overflows)
triode(x) = select2(x > 0, 1.6 * (exp(min(x, 0) / 1.6) - 1), 1 - exp(0 - max(x, 0)));

// One preamp stage: gain, saturation, coupling capacitor
preampStage(g, fc) = *(g) : triode : fi.highpass(1, fc);

brightFilter = _ <: _, fi.highshelf(1, 6, 1200) : select2(bright);

preamp = brightFilter
       : preampStage(gain, 30)
       : preampStage(4, 120)
       : *(0.4);

toneStack = fi.lowshelf(1, bass, 150)
          : fi.peak_eq(middle, 650, 800)
          : fi.highshelf(1, treble, 2500);

// Sag: the louder the signal entering the power amp, the lower its drive
powerAmp(x) = ma.tanh(x * master * sagGain) * 0.9 : fi.highshelf(1, presence, 3500)
with {
    env = x * master : abs : an.amp_follower_ar(0.02, 0.25);
    sagGain = 1 / (1 + 2 * sag * env);
};

cabinetFilter = fi.highpass(2, 75)
              : fi.peak_eq(4, 110, 60)     // low speaker resonance
              : fi.peak_eq(-5, 450, 400)   // mid scoop of a closed back
              : fi.peak_eq(3, 2500, 1500)  // upper-mid cone bump
              : fi.lowpass(4, 5000);       // steep speaker roll-off

cabSection = _ <: cabinetFilter, _ : select2(cabinet);

process = fi.highpass(1, 40) : preamp : toneStack : powerAmp : cabSection : *(level);
