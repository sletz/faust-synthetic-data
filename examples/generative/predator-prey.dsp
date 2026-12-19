// Predator and prey: a Lotka-Volterra system written with letrec
// Two populations drive a small generative piece. The prey (x) grows by
// itself and is eaten; the predators (y) grow by eating and die otherwise:
//   dx/dt = x (a - y)        dy/dt = y (x - c)
// The populations chase each other in a closed cycle: prey boom, predators
// follow, prey crash, predators starve, and again. The prey sets the
// density and pitch of a pentatonic arpeggio, the predators the level and
// brightness of a low drone. Restart puts both populations back to their
// starting values; Speed sets how many seconds one simulated time unit
// lasts.
//
// The system is solved on logarithms (u = ln x, v = ln y), which keeps the
// populations positive, by the semi-implicit (symplectic) Euler method:
// u is updated first and the new u is used to update v. Plain Euler would
// spiral outwards; this scheme keeps the cycle closed.
//
// `letrec { 'u = ...; 'v = ...; }` defines a group of signals by their next
// value: `'u = e` means u(t) = e computed from the values at t - 1, so the
// one-sample delays of the recursion are implicit, and every equation can
// read every signal of the group by name. The `where` clause holds
// definitions shared by the equations (here the updated u). The same
// system written with ~ needs a function of the two fed-back signals:
//   (\(u, v).(un(u, v), vn(un(u, v), v))) ~ (_, _)
// in which the order of the feedback cables carries the meaning; letrec
// names them, which reads like the equations above and scales to larger
// systems. The compiler turns the letrec into that ~ form.
//
// Signal flow: letrec (u, v) -> x = e^u, y = e^v ->
//   prey: tick rate and scale degree -> sine pings -> pan
//   predators: drone (sawtooth -> resonant low-pass), level and cutoff
// Techniques: letrec with a where clause, symplectic Euler on log
// populations, a restart trigger injected into the recursion, run-time
// scale lookup with ba.selectn, ba.latch, en.ar, bargraphs via attach.

declare name "Predator Prey";
declare description "Generative piece driven by a Lotka-Volterra predator-prey system written with letrec";
declare category "generative";
declare tags "letrec, lotka-volterra, predator prey, dynamical system, generative, arpeggio, drone";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// ---------------- controls
speed   = hslider("h:[0]System/[0]Speed [unit:units/s] [scale:log]", 0.8, 0.05, 5, 0.01);
growth  = hslider("h:[0]System/[1]Prey growth", 1, 0.3, 2, 0.01);
decay   = hslider("h:[0]System/[2]Predator decay", 1, 0.3, 2, 0.01);
prey0   = hslider("h:[0]System/[3]Start prey", 2.5, 0.2, 4, 0.01);
restart = button("h:[0]System/[4]Restart");
volume  = hslider("[1]Volume [unit:dB]", -10, -40, 0, 0.1) : ba.db2linear : si.smoo;

// ---------------- the system
// reset is 1 on the very first sample and on each press of Restart
reset = (1 - 1') | (restart > restart');
dt = speed / ma.SR;

populations = exp(u), exp(v)
letrec {
    'u = select2(reset, un, log(prey0));
    'v = select2(reset, v + dt * (exp(un) - decay), 0);   // y starts at 1
    where
        un = u + dt * (growth - exp(v));                    // updated first
};
prey = populations : _, !;
predators = populations : !, _;

// ---------------- the prey: a pentatonic arpeggio, denser when prey abound
x = prey : attach(_, prey : hbargraph("h:[2]Populations/Prey", 0, 6));
tick = os.lf_imptrain(2 + 3 * min(x, 3));
degree = int(min(x, 3) * 3.3);                                // 0..9
note = ba.selectn(10, degree, 0, 2, 4, 7, 9, 12, 14, 16, 19, 21) : ba.latch(tick);
ping = os.osc(ba.midikey2hz(57 + note)) * en.ar(0.002, 0.35, tick) * 0.3;
pan = 0.5 + 0.35 * sin(degree * 1.7);                         // a place per degree

// ---------------- the predators: a drone that swells and opens with them
y = predators : attach(_, predators : hbargraph("h:[2]Populations/Predators", 0, 6));
drone = (os.sawtooth(55) + os.sawtooth(55.3)) * 0.5
      : fi.resonlp(150 * 2 ^ min(y * 1.5, 4), 3, 1) * (0.12 * min(y, 3));

process = ping <: *(1 - pan) + drone, *(pan) + drone : par(i, 2, *(volume));
