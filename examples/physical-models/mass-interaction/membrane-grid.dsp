// Mass-spring membrane (5 x 5 grid)
// A small drum skin made of 25 masses on a square grid, each tied to its
// four neighbours by springs; the masses on the border are tied to the fixed
// rim. Written from the primitives: the whole grid is one recursion over a
// bus of 25 positions, and each cell reads its neighbours with ba.selector.
//
// Scheme: explicit Verlet, per unit mass and per sample:
//   x[n+1] = 2x - x' + K (sum of the 4 neighbours - 4x) - Z (x - x')
//            + Zl (sum of the neighbours' velocities - 4 v) + F
// K is the spring stiffness, Z a damping to the ground (the overall decay)
// and Zl a damping of the relative motion (it shortens the high modes,
// like the losses of a real membrane). The modes of a fixed N x N grid have
// eigenvalues 4 (sin^2(p pi / (2(N+1))) + sin^2(q pi / (2(N+1)))), so the
// lowest mode is tuned exactly by solving cos(theta) = 1 - K lambda_11 / 2
// for K. The scheme is stable while K * lambda_max (lambda_max near 8)
// stays below about 4: the note is limited to 0.068 SR (3 kHz at 44.1 kHz),
// where K is 0.34, and K is also capped at 0.45 for safety.
//
// The mallet and the two pickups can sit anywhere on the grid: their
// position is spread over the four nearest masses (bilinear weights).
//
// Signal flow: gate -> mallet pulse -> bilinear spread over the grid
//              -> 25-mass Verlet grid (~ si.bus(25)) -> two bilinear
//              pickups -> stereo out
// Techniques: recursion over a bus, par over cells with ba.selector for the
// neighbours, mode tuning from the discrete eigenvalues, bilinear weights
// computed from continuous coordinates.

declare name "Membrane Grid";
declare description "5x5 mass-spring membrane (Verlet), tuned lowest mode, movable mallet and stereo pickups";
declare category "physical-models/mass-interaction";
declare tags "mass-interaction, membrane, grid, drum, verlet, mass-spring, stereo, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:6]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 150, 40, 1500, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

strikeX = hslider("[0]Mallet x", 1.4, 0, 4, 0.01);
strikeY = hslider("[1]Mallet y", 1.8, 0, 4, 0.01);
decay   = hslider("[2]Decay [unit:s]", 1.2, 0.1, 5, 0.01);
damping = hslider("[3]High damping", 0.3, 0, 1, 0.01);

N = 5;
NN = N * N;
row(c) = int(c / N);
col(c) = c % N;

// ---------- coefficients ----------
// notes above the stable range (about 0.068 SR, 3 kHz at 44.1 kHz) are
// played at its top
f11 = min(freq, 0.068 * ma.SR);
theta = 2 * ma.PI * f11 / ma.SR;
lambda11 = 8 * sin(ma.PI / (2 * (N + 1))) ^ 2;
// mode (1,1) is damped by Z + Zl * lambda11 per sample; that total, Zt,
// comes from the decay time (pole radius sqrt(1 - Zt)); Zl is a multiple of
// Z, so the highest modes (lambda near 8) decay up to 1 + 16 * damping
// times faster than the lowest
Zt = 1 - 0.001 ^ (2 / (decay * ma.SR));
Z = Zt / (1 + 2 * damping * lambda11);
Zl = 2 * damping * Z;
// exact tuning of mode (1,1), damping included
K = min(0.45, (2 - Zt - 2 * sqrt(1 - Zt) * cos(theta)) / lambda11);  // safety cap

// bilinear weight of cell c for a point at (x, y) in grid coordinates
weight(c, x, y) = max(0, 1 - abs(col(c) - x)) * max(0, 1 - abs(row(c) - y));

// ---------- one Verlet step ----------
// inputs: the 25 positions (fed back by ~) and the mallet force
cell(c) = si.bus(NN + 1) : update
with {
    x(k) = ba.selector(k, NN + 1);
    // neighbour k of cell c, or the fixed rim (0) past the border
    nb(dr, dc) = par(k, NN, *((row(k) == row(c) + dr) & (col(k) == col(c) + dc))), !
               :> _;
    update = si.bus(NN + 1) <: x(c), (nb(-1, 0), nb(1, 0), nb(0, -1), nb(0, 1) :> _),
                               ba.selector(NN, NN + 1)
           : verlet;
    verlet(xc, sumNb, f) = 2 * xc - xc' + K * (sumNb - 4 * xc) - Z * (xc - xc')
                         + Zl * ((sumNb - sumNb') - 4 * (xc - xc'))
                         + f * weight(c, strikeX, strikeY);
};

grid = si.bus(NN + 1) <: par(c, NN, cell(c));

// ---------- mallet and pickups ----------
mallet = (1 - cos(2 * ma.PI * age / width)) * (age < width) * gain * sin(theta) * 4 / width
with {
    width = ma.SR / f11 * 0.3;             // contact: 0.3 period of mode (1,1)
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
};

pickup(x, y) = par(c, NN, *(weight(c, x, y))) :> _;

// the gain leaves room for chords: four loud notes stay below 1
process = mallet : (grid ~ si.bus(NN))
        <: pickup(1, 1.5), pickup(3, 2.5)
        : par(k, 2, fi.dcblocker : *(0.56));
