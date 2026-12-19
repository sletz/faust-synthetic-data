// Power amp and speaker cabinet
// The last two links of a guitar rig, for a preamp, a pedal or a DI signal:
// a push-pull power stage pushed into clipping, then a loudspeaker in its
// cabinet. The power stage is a hard clipper with a bias that makes it
// clip one half of the wave earlier than the other, as a worn output pair
// does; the even harmonics this adds come with a DC offset, removed right
// after by a DC blocker. The clipper is antialiased (first-order ADAA), so
// high drive does not fold harmonics back as inharmonic fizz. The cabinet
// is a band-pass: two first-order high-passes (+12 dB/octave below the
// low corner) and a fourth-order low-pass (-24 dB/octave above the high
// corner), plus the bump of the box's low resonance and a presence control.
//
// Signal flow: input -> drive -> (+ bias) -> aa.hardclip -> - bias
//              -> fi.dcblockerat(10 Hz) -> ef.speakerbp(low, high)
//              -> fi.peak_eq (resonance) -> fi.high_shelf (presence)
//              -> output level -> output
// Techniques: aa.hardclip (antiderivative antialiasing) with a bias for
// asymmetry, the static offset of the bias subtracted, fi.dcblockerat for
// the DC left by the asymmetric clipping, ef.speakerbp as the speaker's
// band-pass, fi.peak_eq and fi.high_shelf for the cabinet's color.

declare name "Power Amp and Cabinet";
declare description "Biased, antialiased power-amp clipper followed by a band-pass speaker cabinet with resonance and presence";
declare category "effects/amps-and-pedals";
declare tags "power amp, cabinet, speaker simulation, adaa, clipping, guitar, dc blocker";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

drive    = vslider("h:Rig/v:[0]Power amp/[0]Drive [unit:dB]", 12, 0, 36, 0.1) : ba.db2linear : si.smoo;
bias     = vslider("h:Rig/v:[0]Power amp/[1]Bias [tooltip:asymmetry of the clipping]", 0.2, 0, 0.6, 0.01) : si.smoo;
lowCorn  = vslider("h:Rig/v:[1]Cabinet/[0]Low corner [unit:Hz] [scale:log]", 90, 40, 250, 1) : si.smoo : max(40);
highCorn = vslider("h:Rig/v:[1]Cabinet/[1]High corner [unit:Hz] [scale:log]", 4500, 2000, 9000, 1) : si.smoo : max(2000);
resGain  = vslider("h:Rig/v:[1]Cabinet/[2]Resonance [unit:dB]", 4, 0, 12, 0.1) : si.smoo;
presence = vslider("h:Rig/v:[1]Cabinet/[3]Presence [unit:dB]", 2, -12, 12, 0.1) : si.smoo;
level    = vslider("h:Rig/v:[1]Cabinet/[4]Output [unit:dB]", -10, -30, 6, 0.1) : ba.db2linear : si.smoo;

// biased hard clipper: the bias moves the clipping point of one half-wave;
// the bias stays below 1, so subtracting it keeps silence at zero
powerAmp = *(drive) : +(bias) : aa.hardclip : -(bias)
         : fi.dcblockerat(10);   // what is left: the DC of the asymmetric clipping

// cabinet: speaker band-pass, low resonance of the box (just above the low
// corner, about half an octave wide), presence shelf
cabinet = ef.speakerbp(lowCorn, highCorn)
        : fi.peak_eq(resGain, 1.4 * lowCorn, 0.6 * lowCorn)
        : fi.high_shelf(presence, 2500);

process = powerAmp : cabinet : *(level);
