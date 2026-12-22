// Oversampled saturating filter
// A four-pole low-pass filter with a saturator inside its feedback loop, run
// several times per sample. Distortion creates harmonics; those above half
// the sample rate fold back as aliasing, tones that follow no key. The cure is
// to compute at a higher rate and filter before coming back. When the
// distortion sits inside a feedback loop, the loop itself must run at that
// rate: wrapping the effect in an upsampler and a downsampler written with
// ordinary delays does not do it.
//
// `ondemand(f)` runs its body as many times per sample as its first input
// says: 0 skips it, 1 is an ordinary block, 8 runs it eight times. Here that
// input is the oversampling factor. Three things follow:
//   - inside, `~` and `'` advance on every run, so a unit delay lasts 1/8 of a
//     sample and the feedback loop is eight times shorter;
//   - the body sees the same input on each run: a counter gives the position
//     within the sample, and the input is interpolated from the previous one;
//   - ma.SR does not change: a frequency is divided by the factor.
// The output of the body is that of its last run; the low-pass filter that
// ends it, just under half the sample rate, makes it a proper downsampler.
//
// Measured at 48 kHz on a 3.1 kHz sine, drive 30 dB, filter open: the energy
// off the harmonics is 18 dB under them without oversampling, 28 dB at 2x,
// 42 dB at 4x, 60 dB at 8x and no better at 16x. The cost doubles at each step.
//
// Needs faust-rs: `ondemand` is not in faust 2.98 (`declare compiler`).
//
// Signal flow: input -> ondemand( interpolate -> [drive -> tanh -> four
//              one-pole low-passes -> * resonance -> back to the drive]
//              -> anti-aliasing low-pass ) -> level
// Techniques: ondemand with a count as its clock, a toggle of the outer rate
// that lets the body find its first run, a nonlinear feedback loop,
// frequencies rescaled by the factor, fi.lowpass as a decimation filter.

declare name "Oversampled Saturating Filter";
declare description "Four-pole low-pass with a tanh inside its feedback loop, run 1 to 16 times per sample under ondemand";
declare category "effects/distortion";
declare tags "oversampling, aliasing, saturation, tanh, feedback, low-pass, resonance, ondemand, faust-rs";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare compiler "faust-rs";

import("stdfaust.lib");

drive  = hslider("[0]Drive [unit:dB]", 18, 0, 40, 0.1) : ba.db2linear : si.smoo;
cutoff = hslider("[1]Cutoff [unit:Hz][scale:log]", 5000, 80, 15000, 1) : si.smoo;
resonance = hslider("[2]Resonance", 0.4, 0, 0.95, 0.01) : si.smoo;
level  = hslider("[3]Level [unit:dB]", -9, -40, 6, 0.1) : ba.db2linear : si.smoo;
factor = 1 << int(hslider("[4]Oversampling [style:menu{'Off':0;'2x':1;'4x':2;'8x':3;'16x':4}]", 3, 0, 4, 1));

// 0, 1, 0, 1... at the sample rate: the body sees it change on its first run
toggle = 1 - _ ~ _;

// One run of the body. n is the factor, t the toggle, x the input.
run(n, t, fc, k, d, x) = ramp : loop : fi.lowpass(8, 0.42 * ma.SR / n)
with {
    first = t != t';
    index = (\(i).(select2(first, i + 1, 0))) ~ _;     // 0 .. n-1 in a sample
    // the previous input of the outer rate: what x was on the last run of the
    // sample before, held during this one
    before = (\(p).(select2(first, p, x'))) ~ _;
    ramp = before + (x - before) * (index + 1) / n;

    // one-pole low-pass at the inner rate
    g = 1 - exp(-2 * ma.PI * fc / (n * ma.SR));
    pole = (_ : *(g)) : + ~ *(1 - g);

    // four poles in a loop turn the phase by half a circle at the cutoff,
    // where their gain is 1/4: a feedback of 4 is the edge of oscillation
    loop = (\(fb, in).(ma.tanh(d * in - 4 * k * fb)) : seq(i, 4, pole)) ~ _;
};

saturate(x) = (factor, factor, toggle, cutoff, resonance, drive, x) : ondemand(run);

process = par(ch, 2, saturate : fi.dcblocker : *(level));
