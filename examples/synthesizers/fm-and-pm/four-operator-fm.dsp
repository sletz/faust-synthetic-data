// Four-operator FM synthesizer with an algorithm selector
// Four sine operators, each with its own frequency ratio, output level and
// envelope, connected by one of eight algorithms, as in four-operator FM
// synthesizers. An algorithm says which operators modulate which others and
// which ones are heard (the carriers). Operator 4 also modulates itself
// through a feedback loop.
//
//   0: 4>3>2>1        1: (3+4)>2>1      2: 4>3>1, 2>1     3: 4>2>1, 3>1
//   4: 4>3, 2>1 (two stacks, carriers 1 and 3)
//   5: 4>1, 4>2, 4>3 (carriers 1, 2, 3)
//   6: 4>3 and carriers 1, 2, 3          7: four carriers (additive)
//
// Signal flow: op 4 (with feedback) -> op 3 -> op 2 -> op 1, each
//              connection weighted 0 or 1 by the algorithm; carriers summed
//              and normalized by their number -> gain
// Techniques: the routing is a table of 0/1 weights per algorithm, read with
// ba.selectn(8, algorithm, ...) for each possible connection, so that one
// signal graph serves all algorithms; feedback with ~ and a two-sample
// average; os.lf_sawpos phases and phase modulation; en.adsr per operator
// inside tgroup tabs.

declare name "Four-Operator FM";
declare description "Four-operator FM synth with eight selectable algorithms, per-operator envelopes and operator feedback";
declare category "synthesizers/fm-and-pm";
declare tags "fm, four operator, algorithm, feedback, phase modulation, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

algorithm = nentry("h:[0]Global/[0]Algorithm", 0, 0, 7, 1) : int;
feedback  = hslider("h:[0]Global/[1]Feedback", 0.3, 0, 1.5, 0.01) : si.smoo;

// default patch: a bright electric bass / brass on algorithm 0
defRatio(i) = ba.take(i, (1, 1, 2, 1));
defLevel(i) = ba.take(i, (1, 0.5, 0.35, 0.25));
defDecay(i) = ba.take(i, (1.5, 0.8, 0.5, 0.3));
defSus(i)   = ba.take(i, (0.6, 0.3, 0.2, 0.1));

// controls of operator i, in one tab per operator
opGroup(i, x) = tgroup("[1]Operators", vgroup("Op %i", x));
ratio(i)   = opGroup(i, hslider("[0]Ratio", defRatio(i), 0.5, 16, 0.01));
level(i)   = opGroup(i, hslider("[1]Level", defLevel(i), 0, 1, 0.01)) : si.smoo;
attack(i)  = opGroup(i, hslider("[2]Attack [unit:s]", 0.002, 0.001, 3, 0.001));
decay(i)   = opGroup(i, hslider("[3]Decay [unit:s]", defDecay(i), 0.01, 6, 0.01));
sustain(i) = opGroup(i, hslider("[4]Sustain", defSus(i), 0, 1, 0.01));
release(i) = opGroup(i, hslider("[5]Release [unit:s]", 0.3, 0.01, 6, 0.01));

twoPi = 2 * ma.PI;
modScale = 2 * ma.PI;   // a modulator at level 1 shifts the phase by 2*pi

// operator i with a phase-modulation input (radians), scaled by its envelope
operator(i, pm) = sin(twoPi * os.lf_sawpos(freq * ratio(i)) + pm) * level(i) * env
with { env = en.adsr(attack(i), decay(i), sustain(i), release(i), gate); };

// connection weights for algorithms 0..7
w(list) = ba.selectn(8, algorithm, list);
c43 = w((1, 0, 1, 0, 1, 0, 1, 0));
c42 = w((0, 1, 0, 1, 0, 1, 0, 0));
c32 = w((1, 1, 0, 0, 0, 0, 0, 0));
c41 = w((0, 0, 0, 0, 0, 1, 0, 0));
c31 = w((0, 0, 1, 1, 0, 0, 0, 0));
c21 = w((1, 1, 1, 1, 1, 0, 0, 0));
// which operators are heard
car2 = w((0, 0, 0, 0, 0, 1, 1, 1));
car3 = w((0, 0, 0, 0, 1, 1, 1, 1));
car4 = w((0, 0, 0, 0, 0, 0, 0, 1));
carriers = 1 + car2 + car3 + car4;

// operator 4 modulates itself through the averaged previous output
op4 = (operator(4) ~ (_ <: (_ + _') * 0.5 * feedback * modScale));
op3 = operator(3, modScale * c43 * op4);
op2 = operator(2, modScale * (c42 * op4 + c32 * op3));
op1 = operator(1, modScale * (c41 * op4 + c31 * op3 + c21 * op2));

process = (op1 + car2 * op2 + car3 * op3 + car4 * op4) / carriers * gain * 0.25;
