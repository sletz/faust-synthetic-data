// Feedback FM operator
// A sine operator whose own output is fed back into its phase. With no
// feedback it is a pure sine; as the feedback grows, harmonics appear and the
// wave leans over until it looks like a sawtooth. Feeding back the average of
// the last two output samples, as many FM synthesizers do, keeps the loop
// from breaking into noise at high settings. Here an envelope drives the
// feedback amount, and the feedback operator can either be heard directly or
// modulate a second sine (a carrier), the classic two-operator layout with
// feedback on the modulator.
//
// Signal flow: feedback operator: sin(2*pi*phase + fb * average(previous
//              outputs)) -> (output | modulates a carrier) -> amp envelope
// Techniques: the ~ operator closing the loop through a two-sample average
// (_ + _') / 2; an en.adsr on the feedback amount; select2 between the two
// routings; phase accumulators with ma.frac.

declare name "Feedback FM";
declare description "Self-modulating sine operator with averaged feedback, enveloped from sine to saw, alone or as a modulator";
declare category "synthesizers/fm-and-pm";
declare tags "fm, feedback, operator, phase modulation, sawtooth, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

feedback = hslider("[0]Feedback", 1.2, 0, 1.8, 0.01) : si.smoo;
fbEnvAmt = hslider("[1]Feedback Envelope", 0.6, 0, 1, 0.01) : si.smoo;
fbDecay  = hslider("[2]Feedback Decay [unit:s]", 0.5, 0.01, 4, 0.01);
routing  = nentry("[3]Routing [style:menu{'Feedback operator alone':0;'Modulating a carrier':1}]", 0, 0, 1, 1);
modRatio = hslider("[4]Operator Ratio", 1, 0.5, 8, 0.5);
index    = hslider("[5]Carrier Index", 2, 0, 8, 0.01) : si.smoo;
release  = hslider("[6]Release [unit:s]", 0.3, 0.01, 4, 0.01);

twoPi = 2 * ma.PI;
phasor(f) = (+(f / ma.SR) : ma.frac) ~ _;

// feedback amount: a fixed part plus a decaying part
fbAmount = feedback * (1 - fbEnvAmt + fbEnvAmt * en.adsr(0.001, fbDecay, 0, release, gate));

// the operator: its phase is offset by the averaged previous output
fbOperator(f) = loop ~ average
with {
    loop(prev)  = sin(twoPi * phasor(f) + fbAmount * prev);
    average(y)  = (y + y') * 0.5;
};

op = fbOperator(freq * modRatio);
carrier = sin(twoPi * phasor(freq) + index * op);

ampEnv = en.adsr(0.003, 1.2, 0.7, release, gate);

process = select2(routing, op, carrier) * ampEnv * gain * 0.25;
