// Tom and conga
// A tuned hand-drum and tom voice built from two decaying resonators whose
// pitch bends during the hit. The resonators are power-normalized waveguide
// resonators, so their pitch can glide without changing their amplitude. A
// short filtered noise burst excites them like a stick or a hand; the
// "Slap" control adds the bright, open-palm slap of a conga.
//
// Signal flow: gate -> rising edge -> noise burst (excitation)
//              -> 2 resonators (fundamental and 1.47x), pitch bent by an
//                 exponential envelope -> + slap noise -> soft clip -> output
// Techniques: fi.nlf2 (normalized second-order resonator) with a loss factor
// computed from the decay time, pitch bend in semitones with
// ba.semi2ratio, ba.impulsify, exponential envelopes as max ~ *(pole).

declare name "Tom and Conga";
declare description "Tuned tom or conga: bending waveguide resonators excited by a noise burst";
declare category "synthesizers/drums";
declare tags "drum, tom, conga, pitch bend, resonator, percussion";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate   = button("gate");
tune   = hslider("[0]Tune [unit:Hz] [scale:log]", 160, 60, 500, 0.1);
bend   = hslider("[1]Bend [unit:st]", 5, -12, 12, 0.1);  // pitch offset at the hit
bendT  = hslider("[2]Bend Time [unit:ms]", 60, 5, 300, 1) / 1000;
decay  = hslider("[3]Decay [unit:ms]", 400, 50, 2000, 1) / 1000;
slap   = hslider("[4]Slap", 0.2, 0, 1, 0.01);
level  = hslider("[5]Level", 0.7, 0, 1, 0.01) : si.smoo;

trig = gate : ba.impulsify;
envelope(t60) = trig : max ~ *(ba.tau2pole(t60 / 6.91));

// pitch glides from tune * 2^(bend/12) back to tune
pitch = tune * ba.semi2ratio(bend * envelope(bendT));

// stick or hand: 3 ms of low-passed noise
excitation = no.noise * envelope(0.003) : fi.lowpass(2, 3000);

// loss factor per sample for a given t60 (fi.nlf2 decays by sqrt(r) per sample)
loss(t60) = exp(-2 * 6.91 / (t60 * ma.SR));

resonator(f, t60) = fi.nlf2(f, loss(t60)) : _, !;   // keep the sine-phase output

drum = excitation <: resonator(pitch, decay), resonator(pitch * 1.47, decay * 0.5)
     :> *(0.8);

slapNoise = no.noise * envelope(0.04) : fi.bandpass(1, 2000, 6000) : *(0.5 * slap);

process = drum + slapNoise : ma.tanh : *(level);
