// Tape varispeed delay
// A tape delay whose motor changes speed while it plays. The echo is late by
// the length of tape between the two heads: at half speed it comes twice as
// late. And its pitch moves with the motor: the tape recorded before the change
// is now read at another speed, so the echo jumps by the interval of the change,
// a fifth for 7 semitones, holds it for the time of one delay, and comes back
// when the tape recorded after the change reaches the playback head. In an echo
// whose delay time just slides, the bend depends on how fast it slides instead.
//
// If d(t) is the delay and v(t) the speed, the tape read now was recorded at
// t - d at the speed v(t - d), and the length between the heads is constant.
// This gives d' = 1 - v(t) / v(t - d): the delay is integrated from the speeds
// at the two heads, and v(t) / v(t - d) is the change of pitch of the echo.
//
// Signal flow: input (+ feedback) -> tanh -> variable delay -> low-pass -> output
//              speed -> motor inertia -> delay equation -> delay time
// Techniques: de.fdelayltv, the Lagrange interpolation made for a delay that
// moves fast, a differential equation integrated with ~, a sum kept in two
// parts, a second delay line for the speed itself, one transport for two channels.

declare name "Tape Varispeed Delay";
declare description "Tape echo with a motor whose speed can be changed: the delay time follows from the speed at both heads, and the echo bends in pitch twice";
declare category "effects/delays";
declare tags "delay, tape, varispeed, lagrange, pitch bend, motor, echo, doppler";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

speed    = hslider("[0]Speed [unit:st] [tooltip:of the motor, 12 semitones for twice the speed]", 0, -12, 12, 0.01);
inertia  = hslider("[1]Inertia [unit:s] [tooltip:how long the motor takes to change its speed]", 0.15, 0.01, 2, 0.01);
spacing  = hslider("[2]Head Spacing [unit:ms] [tooltip:delay at the normal speed]", 350, 40, 600, 1) / 1000;
feedback = hslider("[3]Feedback", 0.5, 0, 0.95, 0.01) : si.smoo;
tone     = hslider("[4]Tone [unit:Hz] [scale:log]", 5000, 500, 12000, 1) : si.smoo : max(500);
mix      = hslider("[5]Mix", 0.4, 0, 1, 0.01) : si.smoo;

MAXD = 2 ^ 18 - 4;   // samples: 600 ms at half speed is 230400 at 192 kHz

v = 2 ^ (speed / 12 : si.smooth(ba.tau2pole(inertia)));   // 0.5 to 2, 1 is the normal speed
tape = spacing * ma.SR;                                    // between the heads, in samples at speed 1

// the delay in samples, one step of the equation for each sample. It is kept as a
// whole number and a fraction: added to 60000 samples, the small steps of the
// equation would be lost in single precision.
delay = (step ~ (_, _)) : + : max(2)
with {
    step(whole, part) = select2(1', int(tape), whole + carry : max(2) : min(MAXD)),
                        select2(1', ma.frac(tape), next - carry)
    with {
        next = part + 1 - v / then + drift;
        carry = floor(next);
        // the speed when this piece was recorded, 1 before the program started
        then = v - 1 : de.fdelay(MAXD, whole + part) : +(1);
        // once the speed is the same at both heads the delay is tape / v: go there
        // in about one second, after a move of the heads or for the rounding errors
        steady = max(0, 1 - 1000 * abs(v - then));
        drift = steady * (tape / v - whole - part) / ma.SR;
    };
};

echo(x) = loop ~ _
with { loop(fb) = x + feedback * fb : ma.tanh : de.fdelayltv(3, MAXD, delay) : fi.lowpass(1, tone) : fi.dcblocker; };

channel(x) = x, echo(x) : si.interpolate(mix);

process = par(c, 2, channel);
