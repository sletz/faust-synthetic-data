// Pan laws compared
// A mono source placed in the stereo field with one of three classic pan
// laws, selected at run time, so that their loudness at the centre can be
// compared by ear and on the two gain meters:
//   - linear:         L = 1 - p,                 R = p            (-6 dB at centre)
//   - constant power: L = cos(p * pi/2),         R = sin(p * pi/2) (-3 dB at centre)
//   - compromise:     L = sqrt((1 - p) * cos(p * pi/2))            (-4.5 dB at centre)
// where p goes from 0 (hard left) to 1 (hard right). The linear law keeps
// the sum of the amplitudes constant (right for coherent signals summed to
// mono), the constant-power law keeps the sum of the powers constant (right
// for loudspeaker listening), and the -4.5 dB law, the geometric mean of the
// two, is the usual compromise of mixing consoles.
//
// Signal flow: input -> level -> (left gain, right gain) -> L, R
// Techniques: each law is a function of the position, the right gain is the
// left law mirrored (law(1 - p)), select3 picks the law, si.smoo on the
// position, attach + hbargraph to show the two gains in dB.

declare name "Pan Laws";
declare description "Mono-to-stereo panner comparing linear, constant-power and -4.5 dB pan laws";
declare category "spatial";
declare tags "pan, panning, pan law, constant power, stereo, gain meter";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

pan   = hslider("[0]Pan [tooltip:-1 is hard left, 1 hard right]", 0, -1, 1, 0.01) : si.smoo;
law   = nentry("[1]Law [style:menu{'Linear (-6 dB)':0;'Constant power (-3 dB)':1;'Compromise (-4.5 dB)':2}]", 1, 0, 2, 1);
level = hslider("[2]Level [unit:dB]", -3, -60, 0, 0.1) : ba.db2linear : si.smoo;

// gain of the LEFT channel for a position q in [0, 1]
linear(q)     = 1 - q;
power(q)      = cos(q * ma.PI / 2);
compromise(q) = sqrt(max(0, linear(q) * power(q)));

panGain(q) = select3(law, linear(q), power(q), compromise(q));

p = (pan + 1) / 2;
gainL = panGain(p);
gainR = panGain(1 - p);   // the same law, seen from the other side

meterL = hbargraph("[3]Left gain [unit:dB]", -60, 0);
meterR = hbargraph("[4]Right gain [unit:dB]", -60, 0);
dB(g)  = ba.linear2db(max(1e-5, g));

process = *(level) <: *(gainL), *(gainR)
        : attach(_, dB(gainL) : meterL), attach(_, dB(gainR) : meterR);
