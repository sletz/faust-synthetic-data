// Stiff string as a chain of masses
// A struck string made of 16 point masses, written from the primitives:
// each mass is pulled by springs to its two neighbours (tension) and by
// "bending" springs that act across three masses (stiffness), so the chain
// can sound like a nylon string, a piano wire or a metal bar.
//
// Scheme: semi-implicit (symplectic) Euler on positions x and velocities v,
// per sample and per unit mass, velocity first:
//   v[n+1] = (1 - Z) v[n] + K L(x) - B L(L(x)) + Zl L(v) + F
//   x[n+1] = x[n] + v[n+1]
// with L the discrete Laplacian x[i-1] - 2 x[i] + x[i+1]. The ends are
// pinned: fixed at 0, and a mirrored ghost mass (x[-1] = -x[1]) closes the
// bending term, so the modes are exact sines and mode n has the eigenvalue
// lambda_n = 4 K s^2 + 16 B s^4, s = sin(n pi / (2 (N + 1))).
// This scheme is equivalent to Verlet: z^2 - (2 - Z - lambda) z + (1 - Z),
// so K is solved for the first mode to land exactly on the note.
//
// Without bending, the discrete chain is dispersive in the other direction
// to a real string (its upper modes are flat); the Stiffness control adds a
// B proportional to K that pulls them up, through harmonic, to the stretched
// partials of a stiff wire.
//
// Stability: the highest mode needs lambda_max (about 4 K + 16 B) below 4.
// K is capped from that bound, so high notes at high stiffness are held at
// the highest stable pitch instead of exploding. Zl (damping of the
// relative motion, which shortens the high modes) stays tiny, far below
// its own limit of 0.5.
//
// Signal flow: gate -> hammer (raised cosine in time and space) ->
//              16 masses (~ over 32 positions and velocities) ->
//              two pickups (positions) -> stereo out
// Techniques: recursion over a 32-signal state, neighbours chosen with
// ba.selector and ghost points, ro.interleave, coefficients solved from
// the scheme's characteristic equation.

declare name "Stiff Mass Chain";
declare description "16-mass string with tension and bending springs (semi-implicit Euler), tuned, from nylon to stiff wire";
declare category "physical-models/mass-interaction";
declare tags "mass-interaction, chain, string, stiffness, inharmonicity, euler, symplectic, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:6]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 196, 40, 600, 0.01);
gain = hslider("gain", 0.7, 0, 1, 0.01);
gate = button("gate");

stiffness = hslider("[0]Stiffness", 0.3, 0, 1, 0.01);
decay     = hslider("[1]Decay [unit:s]", 4, 0.3, 12, 0.01);
damping   = hslider("[2]High damping", 0.3, 0, 1, 0.01);
strikePos = hslider("[3]Strike position", 0.2, 0.1, 0.5, 0.01);

N = 16;

// ---------- coefficients ----------
a1 = 4 * sin(ma.PI / (2 * (N + 1))) ^ 2;        // Laplacian eigenvalue, mode 1
h = 0.02 * stiffness;                            // bending share: B = h K / a1
t60 = select2(gate > 0, 0.25, decay);
// mode 1 is damped by Zt = Z + Zl a1 per sample, set from the decay time;
// Zl is a multiple of Z, so the highest modes (a near 4) decay up to
// 1 + 16 * damping times faster than the first
Zt = 1 - 0.001 ^ (2 / (t60 * ma.SR));
Z = Zt / (1 + 4 * damping * a1);
Zl = 4 * damping * Z;
// MIDI may set freq beyond the slider: keep it in the model's range
fc = max(40, min(freq, 600));
theta = 2 * ma.PI * fc / ma.SR;
lambda1 = 2 - Zt - 2 * sqrt(1 - Zt) * cos(theta); // wanted eigenvalue of mode 1
Kmax = 3.6 / (4 + 16 * h / a1);
K = min(Kmax, lambda1 / (a1 * (1 + h)));
B = h * K / a1;

// ---------- state access ----------
// bus layout: x[1..N] at 0..N-1, v[1..N] at N..2N-1, the force at 2N
sel(k) = ba.selector(k, 2 * N + 1);
// position of mass j (1..N), 0 at the pinned ends (0, N+1), mirrored ghost
// beyond them (-1, N+2)
xs(j) = sel(max(0, min(N - 1, j - 1))) * ((j >= 1) * (j <= N) - (j == -1) - (j == N + 2));
vs(j) = sel(N + max(0, min(N - 1, j - 1))) * ((j >= 1) * (j <= N));

// hammer shape in space: a raised cosine three masses wide at strikePos
spread(i) = max(0, 1 - abs(i - strikePos * (N + 1)) / 1.5);

vNew(i) = si.bus(2 * N + 1)
        <: xs(i - 2), xs(i - 1), xs(i), xs(i + 1), xs(i + 2),
           vs(i - 1), vs(i), vs(i + 1), sel(2 * N)
        : formula
with {
    formula(xm2, xm1, x0, xp1, xp2, vm1, v0, vp1, f) =
        (1 - Z) * v0 + K * (xm1 - 2 * x0 + xp1)
        - B * (xm2 - 4 * xm1 + 6 * x0 - 4 * xp1 + xp2)
        + Zl * (vm1 - 2 * v0 + vp1) + f * spread(i);
};

update = si.bus(2 * N + 1)
       <: par(i, N, sel(i)), par(i, N, vNew(i + 1))
       : si.bus(N), (si.bus(N) <: si.bus(2 * N))
       : (ro.interleave(N, 2) : par(i, N, +)), si.bus(N);

// ---------- hammer in time: raised cosine of 0.3 period ----------
hammer = (1 - cos(2 * ma.PI * age / width)) * (age < width) * gain * theta / width
with {
    width = 0.3 * ma.SR / fc;
    trigger = gate > gate';
    age = (+(1) : *(1 - trigger)) ~ _;
};

pickups = si.bus(N), si.block(N) <: ba.selector(3, N), ba.selector(10, N);

// the gain leaves room for chords: four loud notes stay below 1
process = hammer : (update ~ si.bus(2 * N)) : pickups
        : par(c, 2, fi.dcblocker : *(1.7));
