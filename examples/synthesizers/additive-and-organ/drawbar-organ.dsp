// Drawbar tonewheel organ
// A polyphonic organ in the style of electromechanical tonewheel organs.
// Each key sums nine nearly sinusoidal tones, one per drawbar, at the
// footages 16', 5 1/3', 8', 4', 2 2/3', 2', 1 3/5', 1 1/3' and 1' (sub-octave,
// fifth, fundamental and upper harmonics). A drawbar goes from 0 (off) to 8
// (full), each step about 3 dB. The top tones fold back one octave above
// about 6 kHz, as the highest wheels of the real instrument do. A percussion
// tone on the second or third harmonic decays quickly after each key press,
// and a short burst of filtered noise imitates the key click.
//
// Signal flow: freq -> 9 sines (ratios, fold-back) * drawbar levels -> sum
//              + percussion (decaying sine) + key click (noise burst)
//              -> organ on/off envelope -> gain
// Techniques: par(i, 9, ...) with ratios taken from a list by ba.take and
// summed with :>; drawbar position to gain with ba.db2linear; os.osc;
// en.ar for the percussion and the click; fi.bandpass on the click noise;
// en.asr with 5 ms ramps for the organ gate.

declare name "Drawbar Organ";
declare description "Nine-drawbar tonewheel-style organ with fold-back, harmonic percussion and key click";
declare category "synthesizers/additive-and-organ";
declare tags "organ, drawbar, tonewheel, additive, percussion, key click, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 261.63, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

// footages as frequency ratios (drawbar 1 = 16' ... drawbar 9 = 1'), and the
// default registration 888000000
ratios   = (0.5, 1.5, 1, 2, 3, 4, 5, 6, 8);
defaults = (8, 8, 8, 0, 0, 0, 0, 0, 0);

drawbar(i) = vslider("h:[0]Drawbars/[%i]Drawbar %j", ba.take(i + 1, defaults), 0, 8, 1)
           : si.smoo
with { j = i + 1; };

percOn    = checkbox("h:[1]Percussion/[0]On");
percThird = checkbox("h:[1]Percussion/[1]Third Harmonic");
percFast  = checkbox("h:[1]Percussion/[2]Fast Decay");
clickLvl  = hslider("h:[1]Percussion/[3]Key Click", 0.3, 0, 1, 0.01);

// drawbar 8 = 0 dB, each step down -3 dB, 0 = silent
barGain(d) = ba.if(d > 0, ba.db2linear((d - 8) * 3), 0);

// fold back the tones that would go above the top tonewheel
foldBack(f) = ba.if(f > 6000, f / 2, f);

tone(i) = os.osc(foldBack(freq * ba.take(i + 1, ratios))) * barGain(drawbar(i));
tonewheels = par(i, 9, tone(i)) :> _;

percussion = percOn * os.osc(freq * select2(percThird, 2, 3))
           * en.ar(0.001, select2(percFast, 1.0, 0.25), gate);

keyClick = clickLvl * no.noise * en.ar(0.0005, 0.006, gate) : fi.bandpass(1, 1500, 5000);

organGate = en.asr(0.005, 1, 0.008, gate);

process = (tonewheels + percussion + keyClick) * organGate * gain * 0.08;
