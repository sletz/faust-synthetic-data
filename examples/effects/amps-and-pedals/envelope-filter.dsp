// Envelope filter (auto-wah)
// The "quack" of funk guitar and bass: a resonant filter whose cutoff follows
// how hard the strings are played. An envelope follower measures the level
// of the input; the envelope, scaled by the Sensitivity, moves the cutoff
// between the Low and High frequencies, upward (the classic sweep) or
// downward. The filter can be a low-pass, a band-pass or a high-pass.
//
// The envelope follower is a rectifier followed by a one-pole smoother whose
// coefficient switches between a fast attack and a slower release. The filter
// is a state-variable filter in its topology-preserving (trapezoidal) form,
// after Zavalishin's "The Art of VA Filter Design": it stays stable and keeps
// its tuning when the cutoff moves at audio rate.
//
// Signal flow: input -> |x| -> attack/release smoother -> sensitivity
//   -> exponential map to Hz -> SVF cutoff;  input -> SVF -> mode -> mix
// Techniques: written from primitives: the follower is a ~ loop with a
// select2 between two coefficients, the SVF is a ~ loop over two states
// returning low-pass, band-pass and high-pass at once, ba.selectn picks the
// mode.

declare name "Envelope Filter";
declare description "Auto-wah: envelope follower driving a resonant TPT state-variable filter, up or down";
declare category "effects/amps-and-pedals";
declare tags "auto-wah, envelope filter, svf, envelope follower, funk, resonant filter";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

sensitivity = hslider("[0]Sensitivity [unit:dB]", 12, 0, 36, 0.1) : ba.db2linear;
lowFreq     = hslider("[1]Low [unit:Hz] [scale:log]", 250, 80, 1000, 1) : si.smoo;
highFreq    = hslider("[2]High [unit:Hz] [scale:log]", 2500, 800, 6000, 1) : si.smoo;
resonance   = hslider("[3]Resonance (Q)", 4, 0.7, 12, 0.01) : si.smoo;
attack      = hslider("[4]Attack [unit:ms]", 5, 1, 50, 0.1);
release     = hslider("[5]Release [unit:ms]", 120, 20, 800, 1);
mode        = nentry("[6]Mode [style:menu{'low-pass':0;'band-pass':1;'high-pass':2}]", 1, 0, 2, 1);
down        = checkbox("[7]Sweep down");
mix         = hslider("[8]Mix", 1, 0, 1, 0.01) : si.smoo;

// One-pole coefficient for a time constant in ms
coef(ms) = exp(-1 / (ms * 0.001 * ma.SR));

// Peak follower: fast when rising, slow when falling
follower(x) = abs(x) : (smoother ~ _)
with {
    smoother(prev, in) = in + c * (prev - in)
    with {
        c = select2(in > prev, coef(release), coef(attack));
    };
};

// Envelope (0..1) to cutoff, on an exponential (musical) scale
cutoff(env) = lowFreq * pow(highFreq / lowFreq, position)
with {
    e = min(1, env * sensitivity);
    position = select2(down, e, 1 - e);
};

// TPT state-variable filter: returns low-pass, band-pass, high-pass
svf(fc, q, x) = (tick ~ (_, _)) : !, !, _, _, _
with {
    g  = tan(ma.PI * min(fc, 0.45 * ma.SR) / ma.SR);
    k  = 1 / q;
    a1 = 1 / (1 + g * (g + k));
    tick(s1, s2) = 2 * bp - s1, 2 * lp - s2, lp, bp, hp
    with {
        hp = (x - (g + k) * s1 - s2) * a1;
        bp = g * hp + s1;
        lp = g * bp + s2;
    };
};

// The band-pass of the SVF peaks at Q: scaled by 1/Q it peaks at 0 dB. The
// low-pass and high-pass peak near Q too, and are scaled by 1/sqrt(Q) as a
// compromise between their resonance and their pass band.
wah(x) = svf(cutoff(follower(x)), resonance, x)
       : *(norm), /(resonance), *(norm)
       : ba.selectn(3, mode)
with {
    norm = 1 / sqrt(resonance);
};

process(x) = x * (1 - mix) + wah(x) * mix : *(0.9);
