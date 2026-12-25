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
// average; os.lf_sawpos phases and phase modulation; one environment for an
// operator, with its controls in a tgroup tab, whose start values are replaced
// between brackets: the patch reads one line per operator.

declare name "Four-Operator FM";
declare description "Four-operator FM synth with eight selectable algorithms, per-operator envelopes and operator feedback";
declare category "synthesizers/fm-and-pm";
declare tags "fm, four operator, algorithm, feedback, phase modulation, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

algorithm = nentry("h:[0]Global/[0]Algorithm", 0, 0, 7, 1) : int;
feedback  = hslider("h:[0]Global/[1]Feedback", 0.3, 0, 1.5, 0.01) : si.smoo;

modScale = 2 * ma.PI;   // a modulator at level 1 shifts the phase by 2*pi

// Operator number i, as an environment, with its controls in a tab of its own.
// `ratio`, `level`, `decay` and `sustain` are the start values of the controls,
// given by the patch; `out(pm)` is its sound for a phase modulation in radians.
operator(i) = environment {
    tab(x) = tgroup("[1]Operators", vgroup("Op %i", x));
    frequency = freq * tab(hslider("[0]Ratio", ratio, 0.5, 16, 0.01));
    amplitude = tab(hslider("[1]Level", level, 0, 1, 0.01)) : si.smoo;
    env = en.adsr(tab(hslider("[2]Attack [unit:s]", 0.002, 0.001, 3, 0.001)),
                  tab(hslider("[3]Decay [unit:s]", decay, 0.01, 6, 0.01)),
                  tab(hslider("[4]Sustain", sustain, 0, 1, 0.01)),
                  tab(hslider("[5]Release [unit:s]", 0.3, 0.01, 6, 0.01)), gate);

    out(pm) = sin(2 * ma.PI * os.lf_sawpos(frequency) + pm) * amplitude * env;
};

// the patch, one line per operator: a bright electric bass / brass on algorithm 0
op1 = operator(1)[ratio = 1; level = 1;    decay = 1.5; sustain = 0.6;];
op2 = operator(2)[ratio = 1; level = 0.5;  decay = 0.8; sustain = 0.3;];
op3 = operator(3)[ratio = 2; level = 0.35; decay = 0.5; sustain = 0.2;];
op4 = operator(4)[ratio = 1; level = 0.25; decay = 0.3; sustain = 0.1;];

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
s4 = op4.out ~ (_ <: (_ + _') * 0.5 * feedback * modScale);
s3 = op3.out(modScale * c43 * s4);
s2 = op2.out(modScale * (c42 * s4 + c32 * s3));
s1 = op1.out(modScale * (c41 * s4 + c31 * s3 + c21 * s2));

process = (s1 + car2 * s2 + car3 * s3 + car4 * s4) / carriers * gain * 0.25;
