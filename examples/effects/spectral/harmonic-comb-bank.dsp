// Harmonic comb bank with spectral hold
// Six feedback comb filters in parallel, tuned to the first partials of a
// fundamental (optionally stretched like a piano string), turn the input into
// a ringing harmonic spectrum. Hold raises the feedback to almost 1 and
// closes the input, so the spectrum that was ringing at that moment keeps
// sounding, a freeze-like effect obtained without any FFT. A low-pass filter
// inside each loop makes high partials die first; a dc blocker at the
// output removes the offset that combs accumulate at 0 Hz.
//
// Signal flow: input -> (x input gate) -> 6 x [ + -> interpolated delay
//              -> one-pole low-pass -> x feedback -> back ] -> sum -> mix
// Techniques: a fractional delay written by hand from two @ taps and a linear
// interpolation, a one-pole low-pass written with ~, the feedback loop of
// each comb closed with ~, par and :> over the combs, fi.dcblocker, partial
// k tuned to f * k^(1 + stretch), si.smoo on the hold so that the input fades
// out and the feedback rises without a click.

declare name "Harmonic Comb Bank";
declare description "Six feedback combs tuned to the partials of a note, with a hold that freezes the ringing spectrum";
declare category "effects/spectral";
declare tags "comb filter, resonator, harmonic, freeze, hold, feedback";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

nCombs = 6;

freq     = hslider("[0]Frequency [unit:Hz] [scale:log]", 110, 40, 800, 0.1) : si.smoo;
stretch  = hslider("[1]Stretch", 0, 0, 0.05, 0.001);
feedback = hslider("[2]Feedback", 0.95, 0, 0.995, 0.001);
damping  = hslider("[3]Damping", 0.3, 0, 0.9, 0.01);
hold     = checkbox("[4]Hold");
holdGain = hslider("[5]Hold level [unit:dB]", 9, 0, 18, 0.1);
mix      = hslider("[6]Mix", 0.5, 0, 1, 0.01) : si.smoo;

holdRamp = hold : si.smoo;

// while holding, the feedback rises to 0.9999 and the damping falls to 0,
// so that the ringing partials lose only a fraction of a dB per second
loopGain = feedback + (0.9999 - feedback) * holdRamp;
loopDamping = damping * (1 - holdRamp);

maxDelay = 2048; // samples: 40 Hz at 48 kHz is 1200 samples

// fractional delay of d samples, linear interpolation between two taps
fracDelay(d) = _ <: @(i), @(i + 1) : *(1 - a), *(a) :> _
with {
    di = max(1, min(maxDelay - 2, d));
    i  = int(di);
    a  = di - i;
};

// one-pole low-pass inside the loop: y = (1 - c) x + c y'
onePole(c) = *(1 - c) : + ~ *(c);

// feedback comb tuned to partial k; the -1 sample compensates the
// one-sample delay that ~ adds in the loop
comb(k) = (+ : fracDelay(period - 1) : onePole(loopDamping)) ~ *(loopGain)
with {
    partialFreq = freq * k ^ (1 + stretch);
    period = ma.SR / min(partialFreq, 0.45 * ma.SR);
};

// The output is scaled by (1 - feedback), the knob and not the held loop
// gain. Once the input is closed only the narrow resonances keep ringing,
// which is quieter than the live sound: Hold level makes up for it.
bank = *(1 - holdRamp) <: par(k, nCombs, comb(k + 1)) :> *(2 * (1 - feedback))
     : fi.dcblocker : *(ba.db2linear(holdGain * holdRamp));

process = _ <: *(1 - mix), (bank : *(mix)) :> _;
