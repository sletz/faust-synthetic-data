// Dattorro plate reverb
// The plate reverberator described by Jon Dattorro in "Effect Design, Part 1:
// Reverberator and Other Filters" (J. Audio Eng. Soc., 1997), written here
// from its published block diagram. The mono input goes through a pre-delay,
// a bandwidth low-pass and four input diffusers (allpasses), then into a
// "tank": two halves in a figure-eight loop, each with a modulated allpass,
// a delay, a damping low-pass, a decay gain, a second allpass and a second
// delay. The modulation of the first allpasses keeps the tail from ringing.
// The stereo output is not the end of the loop but a sum of seven taps read
// at fixed points inside the tank, different for each side.
//
// Signal flow: (L + R) / 2 -> pre-delay -> bandwidth LP -> 4 diffusers
//              -> tank: left half -> * decay -> right half -> * decay -> left
//              half...; L, R = sums of 7 taps each -> dry/wet mix
// Techniques: allpasses written as recursions that also output their inner
// state (to tap it), de.fdelay for the modulated allpasses, @ taps on the
// delay lines, a two-channel ~ loop crossing the halves, a reorder function
// with pattern arguments, delay lengths given at 29761 Hz and rescaled.

declare name "Dattorro Plate Reverb";
declare description "Plate reverb after Dattorro (1997): input diffusers and a modulated figure-eight tank with stereo output taps";
declare category "effects/reverbs";
declare tags "reverb, plate, dattorro, allpass, tank, stereo, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

predelay  = hslider("h:Plate/[0]Pre-delay [unit:ms]", 10, 0, 100, 1) : si.smoo;
bandwidth = hslider("h:Plate/[1]Bandwidth", 0.9995, 0.1, 0.9999, 0.0001) : si.smoo;
decay     = hslider("h:Plate/[2]Decay", 0.6, 0, 0.95, 0.01) : si.smoo;
damping   = hslider("h:Plate/[3]Damping", 0.3, 0, 0.9, 0.01) : si.smoo;
modDepth  = hslider("h:Plate/[4]Mod Depth [unit:samples]", 16, 0, 32, 0.1) : si.smoo;
mix       = hslider("h:Plate/[5]Mix", 0.3, 0, 1, 0.01) : si.smoo;

// lengths in the paper are given at 29761 Hz
k(n) = int(n * ma.SR / 29761) : max(2); // at least 2: the loops use @(d - 1)
MAXMOD = 2 ^ 13; // samples, for the modulated allpasses at up to 192 kHz

// decay diffusion 2 follows the decay, as in the paper
diffusion2 = decay + 0.15 : max(0.25) : min(0.5);

// allpass v(n) = x + g v(n-d), y(n) = v(n-d) - g v(n); outputs y and v
allpassTap(d, g) = (+ <: @(d - 1), *(-g), _) ~ *(g) : (mem, _ :> _), _;
allpass(d, g) = allpassTap(d, g) : _, !;

// same allpass with a fractional, LFO-modulated delay
modAllpass(d, phase, g) = (+ <: de.fdelay(MAXMOD, dm - 1), *(-g)) ~ *(g) : mem, _ :> _
with {
    dm = k(d) + modDepth * ma.SR / 29761 * os.oscp(1.0, phase);
};

onePoleLP(c) = *(1 - c) : + ~ *(c); // c = 0: no filtering

// from the input to the tank
inputChain = de.fdelay(2 ^ 15, predelay * ma.SR / 1000)
           : *(bandwidth) : + ~ *(1 - bandwidth)  // bandwidth low-pass
           : allpass(k(142), 0.75) : allpass(k(107), 0.75)
           : allpass(k(379), 0.625) : allpass(k(277), 0.625);

// one half of the tank; outputs: its end, its share of L, its share of R
// (tap positions and signs from Table 2 of the paper)
leftHalf(x) = s3 @ k(3720), outL, outR
with {
    s1 = x : modAllpass(672, 0, -0.7);
    s2 = s1 @ k(4453) : onePoleLP(damping) : *(decay);
    ap = s2 : allpassTap(k(1800), diffusion2);
    s3 = ap : _, !;
    v  = ap : !, _;
    outL = 0 - s1 @ k(1990) - v @ k(187) - s3 @ k(1066);
    outR = s1 @ k(353) + s1 @ k(3627) - v @ k(1228) + s3 @ k(2673);
};

rightHalf(x) = s3 @ k(3163), outL, outR
with {
    s1 = x : modAllpass(908, ma.PI / 2, -0.7);
    s2 = s1 @ k(4217) : onePoleLP(damping) : *(decay);
    ap = s2 : allpassTap(k(2656), diffusion2);
    s3 = ap : _, !;
    v  = ap : !, _;
    outL = s1 @ k(266) + s1 @ k(2974) - v @ k(1913) + s3 @ k(1996);
    outR = 0 - s1 @ k(2111) - v @ k(335) - s3 @ k(121);
};

// the figure eight: each half receives the other's end, scaled by the decay
halves(fromL, fromR, x) = leftHalf(x + fromR), rightHalf(x + fromL) : reorder
with {
    reorder(lEnd, lL, lR, rEnd, rL, rR) = lEnd, rEnd, lL + rL, lR + rR;
};

// the energy of the tail grows as 1 / (1 - decay^2): the output gain makes
// up for it (where the paper uses a fixed 0.6), so the level stays even
outGain = 0.3 * sqrt(1 - decay * decay);

tank = halves ~ (*(decay), *(decay)) : !, !, *(outGain), *(outGain);

process(l, r) = (l + r) / 2 : inputChain : tank
              : *(mix) + l * (1 - mix), *(mix) + r * (1 - mix);
