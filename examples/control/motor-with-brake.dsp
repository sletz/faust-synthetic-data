// Motor with two speeds and a brake
// The control part of a rotating speaker, alone: a rotor with a slow speed, a
// fast speed, and a brake that stops it facing the listener. It is heard here
// on a simple pan and tremolo.
//
// Two things make such a rotor sound real. Its speed changes with inertia, and
// it takes longer to slow down than to speed up. And when it stops, it stops
// in front: the sound does not stay in a random corner of the room.
//
// Stopping at a place is harder than stopping. If the brake simply slows the
// rotor down, the angle where it ends depends on when the brake was pressed.
// Here the brake first brings the rotor to a crawl, then waits for the place
// where its speed is what is left of the turn times a constant, and from there
// on the speed follows what is left:
//   speed = HOLD * (1 - angle)
// so that the rotor comes to the front ever more slowly and never passes it.
// The handover is made where the two speeds are equal, as (1 - angle) shrinks:
// nothing jumps. The crawl makes sure that this place is reached.
//
// Signal flow: switches -> target speed -> inertia -> angle
//              <- what is left of the turn (brake) ; angle -> pan and level
// Techniques: a state machine with three states (speed, angle, caught) in one
// ~ loop, two time constants chosen by the direction of the change, a crossing
// found with ', a latch released by a switch, the angle shown by a bargraph kept with attach.

declare name "Motor with Brake";
declare description "Rotor with slow and fast speeds, uneven inertia and a brake that parks it facing the listener, driving a pan";
declare category "control";
declare tags "motor, rotor, inertia, brake, parking, state machine, auto-pan, rotary";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

mode  = nentry("[0]Motor [style:menu{'Slow':0;'Fast':1;'Brake':2}]", 1, 0, 2, 1);
slow  = hslider("[1]Slow [unit:Hz]", 0.8, 0.1, 2, 0.01);
fast  = hslider("[2]Fast [unit:Hz]", 6.6, 3, 10, 0.01);
up    = hslider("[3]Speed-up [unit:s]", 0.5, 0.05, 5, 0.01);
down  = hslider("[4]Slow-down [unit:s]", 1.2, 0.05, 5, 0.01);
depth = hslider("[5]Depth", 0.8, 0, 1, 0.01) : si.smoo;

braking = mode == 2;
target  = (slow, fast, CRAWL) : ba.selectn(3, mode);

CRAWL = 0.4;    // turns per second
HOLD  = 3;      // 1/s: the last part of the turn is made with a time constant of 1/3 s

// speed in turns per second, angle in turns (0 is the front), caught = 1 once
// the brake holds the rotor
motor = turn ~ (_, _, _)
with {
    turn(speed, angle, caught) = newSpeed, ma.frac(angle + newSpeed / ma.SR), held
    with {
        pole  = ba.if(target > speed, ba.tau2pole(up), ba.tau2pole(down));
        free  = target + (speed - target) * pole;
        left  = 1 - angle;                              // up to the front, ]0, 1]
        slower = free < HOLD * left;
        // the curve HOLD * left comes down on the speed of the rotor
        held  = braking & (caught | (slower' & (slower == 0)));
        newSpeed = ba.if(held, HOLD * left, free);
    };
};

// the bargraph of the speed is kept by attaching it to the angle
angle = motor : (hbargraph("[6]Speed [unit:Hz]", 0, 10), _, !) : ro.cross(2) : attach
      : hbargraph("[7]Angle [unit:turn]", 0, 1);

// facing the listener the sound is at its loudest and in the middle
pan   = 0.5 + 0.5 * depth * sin(2 * ma.PI * angle);
swell = 1 - 0.4 * depth * (0.5 - 0.5 * cos(2 * ma.PI * angle));

process = + : *(0.7 * swell) <: *(sqrt(1 - pan)), *(sqrt(pan));
