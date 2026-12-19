// Bouncing ball (nonlinear contact)
// A small ball dropped on a resonant surface: it falls under gravity, hits,
// bounces back a little lower each time, and the bounces come faster and
// faster until it rests. The rhythm is not programmed: it comes out of the
// physics of the contact.
//
// The ball is one mass in SI units (height in meters, velocity in m/s)
// under gravity. The contact with the floor is a Hunt-Crossley force: a
// Hertz spring k * d^1.5 (d the compression, the 1.5 power is that of two
// elastic spheres), multiplied by (1 + lambda * compression speed), so the
// contact loses energy at each bounce. The restitution is therefore not a
// constant: fast impacts lose more, which is what real balls do.
//
// Scheme: semi-implicit (symplectic) Euler, velocity first:
//   v[n+1] = v[n] + (F(y[n], v[n]) / m - g) * dt,  y[n+1] = y[n] + v[n+1] * dt
// The contact stiffness gives a contact time of a fraction of a millisecond,
// i.e. an angular rate times dt well below 2, the stability limit of the
// scheme, for every drop height of the control range.
//
// The contact force is what we hear: it drives three modes of the surface
// (pm.modeFilter), tuned by a surface-pitch control; a little of the force
// itself is added for the click of the ball.
//
// Signal flow: gate (drop) -> ball (gravity + Hunt-Crossley contact, Euler)
//              -> contact force -> 3 surface modes + click -> out
// Techniques: a two-state recursion (position, velocity) with ~, state
// reset on a trigger with select2, a power-law nonlinearity, SI units with
// dt = 1 / SR.

declare name "Bouncing Ball";
declare description "Ball dropped on a resonant surface: gravity, Hunt-Crossley contact, symplectic Euler";
declare category "physical-models/mass-interaction";
declare tags "mass-interaction, contact, collision, hunt-crossley, hertz, bouncing, gravity, euler";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

gate     = button("[0]gate");
height   = hslider("[1]Drop height [unit:m]", 0.3, 0.02, 1, 0.01);
bounce   = hslider("[2]Bounciness", 0.6, 0, 1, 0.01);
surface  = hslider("[3]Surface pitch [unit:Hz] [scale:log]", 900, 200, 4000, 1);
ring     = hslider("[4]Surface ring [unit:s]", 0.25, 0.02, 2, 0.01);

g = 9.81;
m = 0.01;                          // 10 g
k = 2e8;                           // Hertz contact stiffness [N / m^1.5]
lambda = 0.02 + 0.5 * (1 - bounce);  // Hunt-Crossley damping [s / m]
dt = 1 / ma.SR;

trigger = gate > gate';
dropped = max(trigger) ~ _;        // no gravity before the first drop

// contact force (upward) for position y (floor at 0) and velocity v
contact(y, v) = k * d ^ 1.5 * max(0, 1 - lambda * v)
with { d = max(0, 0 - y); };       // compression; -v is the compression speed

// one Euler step; the state is (y, v), restarted at (height, 0) on a drop
ball(y, v) = select2(trigger, yNew, height), select2(trigger, vNew, 0), f
with {
    f = contact(y, v);
    vNew = v + (f / m - g * dropped) * dt;
    yNew = y + vNew * dt;
};

force = ball ~ (_, _) : !, !, _;

// the surface: three modes driven by the contact force
modes = _ <: pm.modeFilter(surface, ring, 1),
             pm.modeFilter(surface * 2.32, ring * 0.6, 0.6),
             pm.modeFilter(surface * 4.25, ring * 0.35, 0.4) :> _;

// the force is heard as the velocity change it gives the ball per sample
// (F dt / m, in m/s): its sum over one impact is the change of velocity
process = force * dt / m <: modes * 0.05, *(0.2) :> ma.tanh;
