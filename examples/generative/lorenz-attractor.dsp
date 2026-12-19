// Lorenz attractor
// The Lorenz system (Lorenz, 1963), three coupled differential equations
// whose solution wanders forever around two lobes without repeating,
// integrated at audio rate. The x and y coordinates become the left and
// right channels. "Speed" is the integration step: small steps give a slow
// rumble, large ones a raspy, pitched noise. The classic chaotic values are
// sigma = 10, rho = 28, beta = 8/3; lowering rho below about 24.7 lets the
// orbit settle on one lobe after a while. Every state is clamped so that
// the system stays bounded even with the largest steps.
//
// Signal flow: (x, y, z) -> one Euler step -> clamp -> (x, y, z) feedback
//              x, y -> scale -> DC blocker -> tone low-pass -> tanh -> L, R
// Techniques: a three-state recursion with ~ and si.bus(3), Euler
// integration, a one-sample kick (1 - 1') to leave the fixed point at the
// origin, max/min clamping, fi.dcblocker, fi.lowpass, ma.tanh.

declare name "Lorenz Attractor";
declare description "Lorenz chaotic system integrated at audio rate, x and y as stereo outputs";
declare category "generative";
declare tags "chaos, lorenz, attractor, differential equations, euler, noise, generative";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

speed = hslider("[0]Speed", 0.004, 0.0002, 0.02, 0.0001) : si.smoo;  // Euler step
sigma = hslider("[1]Sigma", 10, 1, 20, 0.01) : si.smoo;
rho   = hslider("[2]Rho", 28, 5, 60, 0.01) : si.smoo;
beta  = hslider("[3]Beta", 2.667, 0.5, 5, 0.001) : si.smoo;
tone  = hslider("[4]Tone [unit:Hz] [scale:log]", 6000, 200, 18000, 1);
level = hslider("[5]Level", 0.5, 0, 1, 0.01) : si.smoo;

bound = 300;
clamp(v) = max(0 - bound, min(bound, v));

// one integration step; the first sample pushes the state off the origin
lorenz(x, y, z) = clamp(x1 + dt * sigma * (y - x1)),
                  clamp(y + dt * (x1 * (rho - z) - y)),
                  clamp(z + dt * (x1 * y - beta * z))
with {
    dt = speed;
    x1 = x + (1 - 1');
};

attractor = lorenz ~ si.bus(3) : _, _, !;

finish = /(20) : fi.dcblocker : fi.lowpass(2, tone) : ma.tanh : *(level);

process = attractor : finish, finish;
