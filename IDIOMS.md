# Idiomatic Faust

How to write Faust so that it reads as Faust, and not as C or Python with other
brackets. Each idiom has a form to **write** and, when there is one, the form it
replaces. The programs below are checked by `scripts/check_idioms.py` with faust
and faust-rs, and their label says what was checked:

- `instead`: works, and gives the same samples as `write`. The reason to prefer
  `write` is the reader.
- `wrong`: compiles, but does not give the same samples as `write`. The reason
  is the sound.
- `fails`: does not compile.

`import("stdfaust.lib");` is left out of the programs. The last section says how
to check a program of your own with `faustprobe` and `faustcheck`. `AGENTS.md` has the rules
of the corpus, the section on environments and the list of pitfalls.

One idea is behind most of these idioms: **a Faust program describes a circuit,
not a sequence of actions**. A name stands for a piece of the circuit. Nothing is
assigned, nothing happens before or after, and what looks like a loop is a wire
that comes back.

## Blocks

### Chain the blocks in the order of the signal

`:` lets the program be read from the input to the output, as the "Signal flow"
line of a header. Intermediate names for every step, or calls inside calls, hide
it. Name a step when the name says something that the block does not.

```faust instead
process(x) = y3
with {
    y1 = fi.highpass(2, 100, x);
    y2 = ma.tanh(y1 * 4);
    y3 = y2 * 0.5;
};
```

```faust write
process = fi.highpass(2, 100) : *(4) : ma.tanh : *(0.5);
```

Example: `effects/distortion/emphasis-saturator.dsp`

### Put the settings first and the signal last

A function called with fewer arguments than it has is a block that waits for the
others. With the signal last, `gain(0.5)` is a processor, ready for a `:`, a
`par` or another function. The libraries are written this way.

```faust instead
gain(x, g) = x * g;
process(x) = gain(fi.lowpass(2, 1000, x), 0.5);
```

```faust write
gain(g, x) = x * g;
process = fi.lowpass(2, 1000) : gain(0.5);
```

Example: `effects/dynamics/rms-compressor.dsp`

### Use an operator as a block

`*(0.5)`, `+(1)`, `max(0)` and `/(3)` are blocks with one input. No lambda is
needed. For the operators whose order matters, the missing input is the first
one: `-(1)` subtracts 1. To subtract from 1, write the wire: `1 - _`.

```faust instead
process = \(x).(abs(x)) : \(x).(1 - x) : \(x).(max(x, 0)) : \(x).(x * 0.5);
```

```faust write
process = abs : 1 - _ : max(0) : *(0.5);
```

Example: `effects/dynamics/noise-gate.dsp`

### Name the input when it enters a formula, split it when it feeds blocks

`<:` sends a signal to several blocks and `:>` adds what comes out. When the
signal enters an arithmetic expression several times, a parameter is clearer than
wires that are split, crossed and added.

```faust instead
process = _ <: (_ <: *, _ : *), _ : *(0.5), *(1.5) : ro.cross(2) : -;
```

```faust write
process(x) = 1.5 * x - 0.5 * x ^ 3;
```

Example: `effects/distortion/soft-clipper-family.dsp`

### Pass a block as an argument

A processor is a value like any other. What several effects have in common, a dry
and wet mix, a bypass, a loop, is a function of the effect.

```faust instead
process = _ <: *(0.7), (@(1000) : *(0.3)) :> _ <: *(0.4), (fi.lowpass(2, 800) : *(0.6)) :> _;
```

```faust write
dryWet(mix, effect) = _ <: *(1 - mix), (effect : *(mix)) :> _;
process = dryWet(0.3, @(1000)) : dryWet(0.6, fi.lowpass(2, 800));
```

Example: `utilities/effect-rack.dsp`: a bypass, a stereo version, a mid/side
version and an echo that take any effect

## Repetition

### Repeat with par, seq and sum

Several blocks that differ by a number are one block and an index. `par` places
them side by side, `seq` one after the other, `sum` adds them. The number of
copies becomes a constant, in capital letters, that can be changed in one place.

```faust instead
process = _ <: fi.resonbp(200, 20, 1), fi.resonbp(400, 20, 1),
               fi.resonbp(600, 20, 1), fi.resonbp(800, 20, 1) :> _;
```

```faust write
N = 4;
process = _ <: par(i, N, fi.resonbp(200 * (i + 1), 20, 1)) :> _;
```

Example: `physical-models/percussion-modal/modal-resonator.dsp`

### Write a stereo effect once

The same treatment on both channels is `par(ch, 2, ...)`. Name `l` and `r` only
when the channels meet: mid and side, a linked detector, a ping-pong.

```faust instead
process(l, r) = outL, outR
with {
    outL = ma.tanh(3 * fi.highpass(1, 200, l));
    outR = ma.tanh(3 * fi.highpass(1, 200, r));
};
```

```faust write
process = par(ch, 2, fi.highpass(1, 200) : *(3) : ma.tanh);
```

Example: `effects/filters-and-eq/pole-mixing-filter.dsp`

### Read an index rather than route wires

When the gain of a channel can be computed or read from its index, put it in the
`par`. Two buses interleaved and multiplied pair by pair are for gains that only
exist as signals, such as the outputs of another block.

```faust instead
gains = (1, 0.5, 0.25);
process = (_ <: si.bus(3)), gains : ro.interleave(3, 2) : par(i, 3, *) :> _;
```

```faust write
process = _ <: par(i, 3, *(0.5 ^ i)) :> _;
```

Example: `synthesizers/additive-and-organ/spectral-additive.dsp`

## Time and state

### Write x' for the sample before

`x'` is `x` one sample ago. A change is `x - x'`, a press of a button
`gate > gate'`, the first sample of the program `1 - 1'`. No state has to be
declared for that.

```faust instead
process = _ <: _, @(1) : -;
```

```faust write
process(x) = x - x';
```

Example: `analysis/tuner.dsp`

### Write the recurrence, not the loop body

A recursive filter is a sum whose output comes back: `+ ~ *(0.9)`. In a
translation of C, each line of the loop becomes a definition, and the filter is
lost among names such as `y1` and `tmp`.

```faust instead
process(x) = loop ~ _
with {
    loop(y1) = y
    with {
        a = 0.1 * x;
        b = 0.9 * y1;
        y = a + b;
    };
};
```

```faust write
process = *(0.1) : + ~ *(0.9);
```

Example: `analysis/stereo-correlation-meter.dsp`

### Count the sample that ~ adds

The wire that comes back is one sample late. A loop of N samples therefore
contains a delay of N - 1.

```faust wrong
N = 100;
process = + ~ (@(N) : *(0.5));
```

```faust write
N = 100;
process = + ~ (@(N - 1) : *(0.5));
```

Example: `effects/reverbs/schroeder-reverb.dsp`

### Give a state machine one step function

With several states, write one function from the old states and the input to the
new states, and close it with `~`. The new values may use one another, which is
where the order of the updates of an algorithm is written. The outputs that are
only states are dropped at the end.

```faust instead
// one loop per state, one inside the other
process(force) = (\(p).(p + 0.1 * speed(p))) ~ _
with {
    speed(p) = (\(s).(0.99 * s + 0.1 * (force - p))) ~ _;
};
```

```faust write
// a mass on a spring: the new speed moves the mass
step(position, speed, force) = newPosition, newSpeed
with {
    newSpeed = 0.99 * speed + 0.1 * (force - position);
    newPosition = position + 0.1 * newSpeed;
};
process = step ~ (_, _) : _, !;
```

Example: `physical-models/mass-interaction/bouncing-ball.dsp`

### Count and reset with arithmetic

A comparison is a number, 0 or 1. Multiplying by `1 - reset` sets a counter back
to 0, multiplying by `x > 0` keeps the positive part, adding comparisons counts
them.

```faust instead
reset = ba.pulse(100);
process = (\(n).(select2(reset, n + 1, 0))) ~ _;
```

```faust write
reset = ba.pulse(100);
process = (+(1) : *(1 - reset)) ~ _;
```

Example: `physical-models/strings/karplus-strong.dsp`

### Give times in seconds

A coefficient such as 0.9995 is a time in samples: the sound decays twice as fast
at 96 kHz. `ba.tau2pole` turns a time constant into a pole at any rate, and
`ba.sec2samp` or `ma.SR` turns a time into a delay.

```faust wrong
process = abs : max ~ *(0.9995);
```

```faust write
process = abs : max ~ *(ba.tau2pole(0.045));
```

Example: `synthesizers/drums/drum-machine.dsp`

## Compile time and run time

### Unroll with pattern matching

A function defined for 0 and for `n` is expanded by the compiler, like a `par` or
a `seq` whose copies depend on the one before. This is how a fixed number of
Newton steps, a tree or a polynomial is written.

```faust instead
better(a, y) = (y + a / y) / 2;
process(x) = better(a, better(a, better(a, better(a, a)))) with { a = 1 + abs(x); };
```

```faust write
// square root of a, in n steps of Newton's method from y
root(0, a, y) = y;
root(n, a, y) = root(n - 1, a, (y + a / y) / 2);
process(x) = root(4, a, a) with { a = 1 + abs(x); };
```

Example: `effects/distortion/diode-clipper.dsp`

### Choose a circuit at compile time, a signal at run time

`ba.take`, pattern matching and `case` choose what is built: their index is a
constant, such as the `i` of a `par`. `ba.selectn` and `select2` choose among
signals that are all computed: their index may be a slider.

```faust fails
process = ba.take(1 + int(nentry("Note", 0, 0, 2, 1)), (220, 330, 440)) : os.osc;
```

```faust write
process = (220, 330, 440) : ba.selectn(3, int(nentry("Note", 0, 0, 2, 1))) : os.osc;
```

Example: `effects/reverbs/freeverb-style.dsp` takes its delays from a list,
`control/arpeggiator.dsp` its mode from a menu

### Write a condition with ba.if

`select2(c, a, b)` gives `a` when `c` is 0: the value of the false case comes
first. `ba.if(c, a, b)` has the usual order. Keep `select2` for a choice between
two things numbered 0 and 1, such as a menu.

```faust instead
process(x) = select2(x > 0, select2(x < -0.5, x, -0.5), 0.3 * x);
```

```faust write
process(x) = ba.if(x > 0, 0.3 * x, ba.if(x < -0.5, -0.5, x));
```

Example: `control/motor-with-brake.dsp`

### Write the same thing twice, it is computed once

A name is not a variable that saves a computation. Two identical expressions are
one piece of the circuit, whatever their names and places, so split wires only
when it reads better. Write what each place needs.

```faust instead
process = os.osc(440) * 0.5 <: _, (_ <: *) : _, *(2);
```

```faust write
tone = os.osc(440) * 0.5;
process = tone, 2 * tone ^ 2;
```

Example: `synthesizers/additive-and-organ/shared-tonewheels.dsp`, 117 products of
61 oscillators

### Ask for different noises

For the same reason, `no.noise` written twice is one noise, in the middle of the
stereo image. `no.noises(n, i)` gives n independent ones.

```faust wrong
process = no.noise, no.noise;
```

```faust write
process = no.noises(2, 0), no.noises(2, 1);
```

Example: `synthesizers/drums/drum-machine.dsp`

## Names and places

### Keep a helper inside the function that uses it

What only serves one function goes in its `with { }`, where it can use the
parameters without receiving them. The top level is left for the parts of the
program, the controls and `process`.

```faust instead
omega(f) = 2 * ma.PI * f / ma.SR;
pole(w) = exp(0 - w);
onePole(p) = *(1 - p) : + ~ *(p);
process = onePole(pole(omega(1000)));
```

```faust write
onePole(f) = *(1 - p) : + ~ *(p)
with { p = exp(-2 * ma.PI * f / ma.SR); };
process = onePole(1000);
```

Example: `effects/dynamics/lookahead-limiter.dsp`

### Keep the controls out of the processing

A function with a slider inside has one use. Give it a parameter, and put the
controls together at the top of the program, with their unit, their scale and
their smoothing: the reader finds the interface in one place, and the function
can be used twice, modulated or tested with a constant.

```faust instead
echo = + ~ (@(4409) : *(hslider("Feedback", 0.5, 0, 0.95, 0.01)));
process = echo;
```

```faust write
feedback = hslider("Feedback", 0.5, 0, 0.95, 0.01);

echo(n, g) = + ~ (@(n - 1) : *(g));
process = echo(4410, feedback);
```

Example: `effects/delays/tape-echo.dsp`

### Smooth a control that the sound is multiplied by

A slider moves by steps, and a step in a gain, a mix or a cutoff is a click.
`si.smoo` is a one-pole filter for that; it goes at the end of the definition of
the control, after the conversion of its unit. A button, a menu or a number of
voices is not smoothed.

```faust wrong
level = hslider("Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear;
process = *(level);
```

```faust write
level = hslider("Level [unit:dB]", -6, -60, 0, 0.1) : ba.db2linear : si.smoo;
process = *(level);
```

Example: `effects/distortion/emphasis-saturator.dsp`

### Give a thing with settings an environment

Two rotors, four operators or three tracks are one environment with its settings
replaced between brackets. The section "Environments" of `AGENTS.md` says when
this is worth it and what its rules are.

```faust instead
voice(params) = os.osc(f) * a
with { f = ba.take(1, params); a = ba.take(2, params); };
process = voice((110, 0.5)) + voice((331, 0.2));
```

```faust write
voice = environment { sound = os.osc(frequency) * level; };
low  = voice[frequency = 110; level = 0.5;];
high = voice[frequency = 331; level = 0.2;];
process = low.sound + high.sound;
```

Example: `effects/modulation/rotary-speaker.dsp`

### Call the conversions by their names

`ba.db2linear`, `ba.midikey2hz`, `ba.semi2ratio` and `ba.tau2pole` say what a
number is. The formula makes the reader find out.

```faust instead
process = os.osc(440 * 2 ^ ((57 - 69) / 12)) * 10 ^ (-6 / 20);
```

```faust write
process = os.osc(ba.midikey2hz(57)) * ba.db2linear(-6);
```

Example: `control/sample-hold-glide.dsp`

## Tables

### Give a constant sequence to a waveform

`waveform{...}` gives its size, then its values: it goes directly into `rdtable`.
A `ba.selectn` compares the index with every position, on every sample; keep it
for signals and controls.

```faust instead
step = ba.period(8 * 1000) / 1000 : int;
process = (1, 0, 0, 0.5, 0, 1, 0, 0.5) : ba.selectn(8, step);
```

```faust write
step = ba.period(8 * 1000) / 1000 : int;
process = waveform{1, 0, 0, 0.5, 0, 1, 0, 0.5}, step : rdtable;
```

Example: `synthesizers/drums/drum-machine.dsp`

### Fill a table with a function of time

The second argument of `rdtable` is a signal that runs once, before the sound
starts. With `ba.time` as the index, any formula becomes a table, computed at the
size and at the rate of the program.

```faust instead
N = 256;
shape(i) = sin(2 * ma.PI * i / N) + 0.3 * sin(6 * ma.PI * i / N);
process = shape(ba.period(N));
```

```faust write
N = 256;
shape(i) = sin(2 * ma.PI * i / N) + 0.3 * sin(6 * ma.PI * i / N);
process = rdtable(N, shape(ba.time), ba.period(N));
```

Example: `synthesizers/wavetable/fourier-wavetables.dsp`

## Priorities

### Put a chain that loops in parentheses

`~` binds more than `,`, which binds more than `:`, which binds more than `<:`
and `:>`; arithmetic binds more than all of them. `*(0.1) : + ~ *(0.9)` therefore
needs no parentheses, and `a : b, c : d` is `a : (b, c) : d`. A chain that must
loop as a whole needs some.

```faust fails
process = +(0.01) : ma.frac ~ _;
```

```faust write
process = (+(0.01) : ma.frac) ~ _;
```

Example: `synthesizers/oscillators/polyblep-saw-square.dsp`

## Check what you wrote

Reading a Faust program does not tell whether it sounds right. Two tools answer
with numbers. `faustprobe`, from
[faust-rs](https://github.com/grame-cncm/faust-rs), renders one program offline:
use it while writing. [faustcheck](https://github.com/grame-cncm/faustcheck)
(`python3 -m pip install faustcheck`) runs `faustprobe` on all the programs of a
project and passes fixed judgements: use it before calling a program finished.

**A rewrite must not change the sound.** Give both versions the same noise and
compare the samples. This is how the `instead` programs above are checked.

```sh
faustprobe --double --quiet --in white:1 --compare before.dsp after.dsp
# # compare out0: identical
```

**Ask one question at a time.** The controls of a program, its level, the response
of a filter at one frequency, an expression that is not in a file:

```sh
faustprobe --list-params effect.dsp
faustprobe --double --quiet --in sine:440 -n 48000 --set Mix=1 effect.dsp
faustprobe --double --eval 'fi.lowpass(4, 1000)' --freqresp 1:1000:1000 \
    /usr/local/share/faust/stdfaust.lib
# 1000.0,-3.0102999566398085,-3.141592653589793        Hz, dB, radians
```

The default input is an impulse: say `--in zero` for a generator, and
`--set gate=1` for an instrument, which is silent otherwise.

**Let faustcheck look for what reading does not show.** Each of its suites asks
one question:

| Suite | Finds | The idiom that avoids it |
| --- | --- | --- |
| `sr` | a time or a level that changes with the sample rate | Give times in seconds |
| `clicks` | a control that clicks when it moves | Smooth a control that the sound is multiplied by |
| `extremes`, `jumps` | a loop that blows up at a legal setting, or when a control jumps | bound what enters a loop: `max`, `min` |
| `precision` | a filter ruined by single precision | the library forms that hold it: `fi.svf`, `fi.tf2s` |
| `reinit`, `long` | a state left by the first start, a drift after minutes | wrap a phase with `ma.frac`, do not let it grow |
| `pitch` | an instrument out of tune | Count the sample that ~ adds |
| `attacks` | a note that starts with a click, for one choice of a menu maybe | Do not let a state that is filled at the note reach the output |
| `mutes` | a setting, or a soft note, at which the sound disappears | Test the ends of each range; scale a threshold with what it is compared to |

The programs are listed in a `faustcheck.json`, here two faulty ones:

```faust
// strike.dsp: the decay is written in samples
process = button("gate") : ba.impulsify : + ~ *(0.9995) : *(os.osc(440));
```

```faust
// gain.dsp: the level is not smoothed
process = *(hslider("Level", 0.5, 0, 1, 0.01));
```

```json
{"includes": ["."], "faustprobe": "any",
 "cases": [{"dsp": "strike.dsp"}, {"dsp": "gain.dsp"}]}
```

```sh
python3 -m faustcheck sr faustcheck.json
# [fail] strike (strike.dsp) decay: the envelope stays below -20 dB at 0.12, 0.06, 0.04 s at 44.1, 96, 192 kHz
python3 -m faustcheck clicks faustcheck.json
# [fail] gain (gain.dsp) Level jumping 0 .. 1 at 48000 Hz: a click of 49 dB when it goes from 1 to 0, at 0.581 s (7 of 7 jumps click)
```

With `*(ba.tau2pole(0.045))` and `: si.smoo`, both pass.

**Read a verdict before acting on it.** A menu that changes the filter clicks by
nature, and a saturator fed with noise does not give the same spectrum at every
rate: neither is a mistake. "Not judged" is not "smooth": the control changed
nothing with that input. And no suite says that a program sounds good: compare
it with a reference, and listen.
