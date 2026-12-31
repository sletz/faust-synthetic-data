# AGENTS.md — writing examples for faust-synthetic-data

This repository is a seed corpus of Faust programs, organized by category, from
which synthetic Faust data (code, descriptions, variations, question/answer
pairs) can be generated. Every example must be correct, idiomatic, compiled
and rendered. Rules for coding agents and humans.

## One example = one `.dsp` file

- Path: `examples/<category>/<name>.dsp`, the name in lowercase with hyphens
  (`tape-echo.dsp`). The categories are listed in `CATEGORIES.md`; do not
  create new ones without updating that file.
- Self-contained: it imports only `stdfaust.lib` (or a sibling `.lib` of the
  same folder, rarely). No soundfile that is not in the repository.
- Written for this corpus: never copy code from another project. Re-implement
  a well-known algorithm (Schroeder, Dattorro, Karplus-Strong, Moog ladder...)
  in your own words, and cite the published algorithm in the header when there
  is one.

## Header

```faust
// Tape echo
// A delay line whose time wanders slowly (wow) and quickly (flutter), with a
// low-pass filter and a soft saturator in the feedback loop, as in a tape
// echo. Each repeat is darker and slightly distorted.
//
// Signal flow: input -> (+ feedback) -> modulated delay -> output
// Techniques: de.fdelay, fractional delay modulated by two LFOs, fi.lowpass
// and ma.tanh in the loop, the ~ operator for the feedback.

declare name "Tape Echo";
declare description "Tape-style echo with wow, flutter and a darkening, saturating feedback loop";
declare category "effects/delays";
declare tags "delay, echo, tape, feedback, wow, flutter, saturation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");
```

- The comment says what the program does, its signal flow and the techniques
  it uses, in plain English: it is the natural-language half of the data.
- `declare category` repeats the folder; `declare tags` lists 3 to 10
  lowercase keywords separated by commas.
- `declare license "MIT"`, unless a library function used is GPL, LGPL or
  AGPL: then the license of that function (look it up with
  `faustlib.py show`), and say so in the header comment.
- A program that needs faust-rs (`ondemand`) adds `declare compiler
  "faust-rs";` and says so in its header comment.
- Instruments add `declare options "[midi:on][nvoices:8]";` and use the
  standard `freq`, `gain` and `gate` controls (see `interfaces/`).

## Code

- Write idiomatic Faust: [IDIOMS.md](IDIOMS.md) shows the forms to use and those
  they replace. An idiom is added there with a program for each form, the label
  that says what differs (`instead`, `wrong`, `fails`) and an example of the
  corpus that uses it; then run `scripts/check_idioms.py --index`.
- Look up every library function before calling it
  (`python3 -I ~/.claude/skills/faust-libraries/scripts/faustlib.py show fi.lowpass`):
  argument order, units (Hz or normalized, samples or seconds), constant or
  signal.
- Controls have a label, a unit and a range that make sense (`[unit:Hz]`,
  `[scale:log]` for frequencies, `[unit:dB]`, `[unit:ms]`), defaults that make
  sound, and are smoothed (`si.smoo`) when they would click.
- Group controls with `hgroup`/`vgroup`/`tgroup` when there are more than
  five or six.
- Name the parts (`with { }` blocks, small definitions) so that the code reads
  as the header describes it. Comment the non-obvious lines.
- Vary the style across the corpus: some examples build on the libraries
  (`fi.`, `de.`, `re.`, `pm.`...), others write the algorithm from the
  primitives (`~`, `@`, `rdtable`, `rwtable`, `select2`, `par`, `seq`, `sum`,
  pattern matching, `ba.if`, `ma.SR`). Both are wanted.
- Output stays below 0 dBFS with the default controls; a stereo effect is
  `2 -> 2`, a mono effect `1 -> 1`, an instrument mono or stereo.
- Keep a file under about 150 lines. A program long enough to need more is
  welcome when it is a complete instrument or effect.

## Environments

`environment { ... }` groups definitions under one name. Its fields are read
with a dot, and `e[name = value;]` is the same environment with some of them
replaced: whatever depends on them follows. It costs nothing at run time (the
generated code is the same).

```faust
rotor = environment {
    speed = select2(fast, slow, quick) : si.smooth(ba.tau2pole(inertia));
    heard(mic) = ...;
};
horn = rotor[slow = 0.83; quick = 6.7; inertia = 0.7;];
drum = rotor[slow = 0.67; quick = 5.9; inertia = 3.5;];
process = _ <: horn.heard(0), drum.heard(0) :> _;
```

Use one when the program has a **thing** with a name, settings and parts:

- several of a kind with other settings: rotors, tracks, operators, voices
  (`effects/modulation/rotary-speaker.dsp`, `control/euclidean-rhythms.dsp`,
  `synthesizers/fm-and-pm/four-operator-fm.dsp`);
- a record that would be read by position otherwise: `ba.take(3, params)`, a
  tuple taken apart with `_, !, !`, or parallel lists of the same length;
- a block with several results that others read by name: `line.gate`,
  `line.key` (`control/accent-slide-sequencer.dsp`);
- a setting that is a function: the voice of a track, the pattern of a
  sequencer;
- presets and namespaces (`utilities/preset-bank.dsp`).

Do not use one for a single chain, for the internal variables of one function
(that is what `with { }` is for), or to wrap a whole program. Keep examples in
the other styles too: `case` returning a tuple
(`physical-models/percussion-modal/djembe-pattern-player.dsp`), lists with
`ba.take`, functions of an index. When an example is restructured, its
controls and its samples stay the same: check with `faustprobe --compare`.

Checked with faust and faust-rs:

- **A misspelt setting is silent**: `e[gian = 0;]` compiles and changes
  nothing. Leave a setting that every use must give without a default value:
  forgotten or misspelt, it is then an `undefined symbol`. Give defaults to
  what is meant to be reused with few changes, and say what they are.
- A replacement also reaches the names that the environment takes from outside,
  not only its own fields. And `e.g` finds a `g` defined outside of `e`: it is
  not an error.
- The value is read where the brackets are written: in `e[a = a + 1;]` the
  second `a` is that of the program, not the field.
- `e[...]` is again an environment: it can be named, replaced again, passed to
  a function that reads its fields (`sound(player) = ... player.gate ...`),
  returned by a function or a pattern (`track(n) = environment { ... };`), kept
  in a list and taken with `ba.take`.
- It exists at compile time only: `select2(x, e1, e2).a` does not compile.
  Choose among the fields: `select2(x, e1.a, e2.a)`.
- What is local to a `with { }` inside a field can be neither read nor replaced.
- Two uses with the same settings are one computation; other settings make a
  second one, with its own state.

## Enriching the corpus from Powered by Faust

The projects of <https://faust.grame.fr/community/powered-by-faust/> are a
source of ideas, never of code: nothing from them is copied into the corpus,
whatever their license.

1. After a batch of projects has been added to the page (faustwebsite),
   run `scripts/harvest.py --new-only` (the `powered-by-faust` skill does it
   after each batch). The entries added to the page since the last run are
   found by a git diff against `harvest/last-page-commit`; without
   `--new-only`, a run also takes up to `--limit N` entries of the backlog,
   the entries never scanned. `--dry-run` shows what a run would read. It reads the page, scans the
   `.dsp` files of each new GitHub repository in memory (one request per
   second, nothing written to disk) and records in `harvest/projects.jsonl`
   the library functions and techniques each project uses.
2. Read `harvest/COVERAGE.md`: categories with many projects and few
   examples, library functions common in the projects and absent from the
   corpus, techniques, and the projects scanned in the last run.
3. Write new examples for the gaps, from the library documentation and the
   published algorithms, in your own words. An example may name the project
   that suggested it in its header (`// Idea from: <page anchor URL>`), never
   reproduce its code, structure or parameter values.
4. Check with `scripts/check.py`, then rewrite the report with
   `scripts/harvest.py --report-only`.
5. Update the demo page (see "Demo page" below).

## Pitfalls met while writing the corpus

- A leading minus is not a negation: inside a tuple, `-(1 + cw)` is the
  partial application `_ - (1 + cw)` and adds an input. Write `-1 - cw` or
  `0 - abs(z)`. `exp(-(t - t0) / tau)` has the same trap, and `-ma.PI` is
  refused by faust-rs: write `0 - ma.PI`.
- A bargraph whose output is dropped with `!` is removed as dead code: keep
  it with `attach(x, level : hbargraph(...))`.
- `ba.take` does not index a list of lists such as `((a,b),(c,d))` in faust
  2.98: use several flat lists. And a list put inside another is one element of
  it: with `l = (2, 3)`, `ba.count((1, l, 4))` is 3. Write the long list, and
  take the short one from it: `par(k, 2, ba.take(k + 2, l))`.
- `ba.downSample(freq)` holds for `int(SR/freq)` samples: the reduced rate is
  the host rate divided by an integer.
- `si.smoo` and `si.smooth` start from 0, not from the control's default: a
  smoothed value that divides or sets a gain (a T60, a delay time) must be
  guarded, as in `t60 : si.smoo : max(0.1)`.
- The compiler sorts the labels, and the order numbers in brackets, as text:
  `%i` gives 0, 1, 10, 11, 2, and `[9]` comes after `[99]`. Write `[%2i]%i`,
  which pads the order and leaves the path as it is.
- A polyphonic instrument is measured on a chord, not on one note: a voice that
  peaks at 0.9 alone passes 2 with three. `check.py` wants four notes at
  velocity 127 below 1: lower the output gain, after the limiter if there is
  one. And an exciter made of a short noise burst (`pm.strikeModel`, in
  `pm.djembe`) draws the level of each hit at random, over 20 dB: measure
  thirty of them, `check.py` plays only a few.
- Some names are keywords or library prefixes and do not compile as
  definitions: `waveform`, `lowest`, `component`, `control`, `route`, `round`, `library`,
  `environment`, `where`,
  and the two-letter prefixes of `stdfaust.lib` (`dm`, `fi`, `os`...).
  The iterators `par`, `seq`, `sum` and `prod` cannot name a parameter
  either (`seq` for a sequencer is a syntax error).
- Unnormalized gains: `fi.svf.bp` peaks at Q, `re.stereo_freeverb` has a wet
  gain near 9, `pm.SFFormantModelBP` peaks between 0.8 and 9: scale them.
- `sy.fm` takes frequency deviations in Hz, not modulation indices.
- Brackets in a label outside metadata (`"Gain (dB) [x]"`) break the
  control paths: put explanations in `[tooltip:...]`.
- `os.oscrs`, `os.oscrc` and the functions built on them (`no.lfnoise*`,
  `re.jpverb`, `re.greyhole`) make `faust -lang cpp` warn about rounding
  drift in single precision: use `os.osc` or a latched, low-passed
  `no.noise` instead.
- `ondemand` is not in faust 2.98 ("undefined symbol"), and `faust -json`
  fails on it too: a file that uses it declares `compiler "faust-rs"`, and
  `check.py` compiles and lists its controls with faust-rs
  (`synthesizers/subtractive/on-demand-layer.dsp`).
- `ba.if`, `select2` and `ba.selectn` compute every branch on every sample
  and keep one: putting a costly branch behind a switch saves nothing. Only
  `ondemand` (faust-rs) skips the computation.
- Inside `ondemand(C)`, `'`, `@` and `~` advance only on the samples where
  the body runs, its inputs are read on those samples and its outputs are
  held in between. An edge (`gate > gate'`) or an envelope computed inside
  misses what happened while it did not run: compute it outside and pass it
  in, or put the event in the clock. A held output goes on as a DC offset:
  multiply it outside by what switches it.
- The same holds for a definition of the program that has a memory (an LFO,
  `si.smoo`, a held note) and is only named in the body: it is computed again
  there, in the time of the block. `lfo = os.lf_sawpos(1); 4 : ondemand(lfo)`
  gives a sawtooth of 4 Hz: write `(4, lfo) : ondemand(_)`
  (`physical-models/strings/scanned-slap-bass.dsp`).
- `ondemand(n)` as a loop of `n` turns, one voice or mode per turn: `~` lasts
  one turn, so the state of each voice goes in an `rwtable` read one index ahead.
  A turn costs about three times one filter of a `par` bank: it pays when `n`
  falls or changes, not when it is constant
  (`physical-models/percussion-modal/counted-modes-gong.dsp`).
- Controls are single-precision floats in most hosts: an integer above 2^24
  (a 31-bit random state, a large sample count) does not survive them.
  Split it in two `nentry` (`hi * 65536 + lo`), and give a fraction a step
  of 1/2^24.
- An event that lasts one sample (`gate > gate'`, a button edge) is lost when
  the block that reads it does not run on that sample. Keep it outside until
  the block has run (`keep` in `control/control-rate-player.dsp`).
- `ondemand(N)` with N > 1 runs its body N times in the sample: `~` and `'`
  then last 1/N of a sample, but `ma.SR` does not change. Divide frequencies
  by N, for library filters too
  (`effects/distortion/oversampled-saturating-filter.dsp`).
- `/` is never an integer division: `(i / 2) % 2` gives 0, 0.5, 1, 1.5.
  Write `int(i / 2) % 2`. And a division by a constant is compiled as a
  product by its inverse, so `int(ma.SR / 48000 * n)` can fall one short at
  48 kHz: write `int(ma.SR * n / 48000 + 0.5)`.
- A large number that grows by small steps (a delay time in samples that is
  integrated) loses them in single precision, and `x - x'` of a large smoothed
  value is mostly rounding: a delay of 350 ms was wrong by 40 samples. Keep the
  sum as a whole number and a fraction
  (`effects/delays/tape-varispeed-delay.dsp`), and compare the two precisions.
- `int(12 * ma.log2(2))` is 11: the logarithm falls just under the octave. Add
  0.5 to round, 0.000001 to count what has been passed.
- `de.fdelay` interpolates on two samples: its loss depends on the fraction of
  the delay (at 48 kHz and 8.7 kHz, 0 dB for 10 samples, 1.5 dB for 10.5). Two
  paths that are compared, as those of two microphones, differ by it: use
  `de.fdelay3` (0.3 dB)
  (`spatial/stereo-microphone-arrays.dsp`).
- A mass or a capacitor solved by backward Euler (`(m * q + force) / (m + 1)`)
  loses energy, more at high frequency and at low sample rates: in a loop with
  few losses, the second harmonic moved by 2 dB from 44.1 to 192 kHz. The
  trapezoidal rule loses none
  (`physical-models/winds-and-brass/organ-flue-pipe.dsp`).
- The trapezoidal rule, and the wave digital filters of `wd.` that use it, bend
  the high frequencies: scale the values of the components by `h / tan(h)`, with
  `h = ma.PI * f / ma.SR` at the resonance `f`
  (`effects/amps-and-pedals/guitar-pickup-circuit.dsp`).
- A band-pass biquad written with `sin(w) / (2 * Q)` is unstable above half
  the sample rate, where `sin(w)` is negative. Muting its output is not
  enough, its state still grows: give it no input, or bound its frequency.
- The derivative of a law that is not 0 at rest (the flux in front of a
  pickup) clicks on the first sample: `phi'` is 0 there. Write
  `f(x) - f(x')`, not `phi - phi'`, which is also silent when another
  parameter of `f` moves
  (`physical-models/percussion-modal/tine-piano-magnetic-pickup.dsp`).
- The gain of `pm.modeFilter` is referred to 44.1 kHz: struck by a pulse of
  area 1, it rings half as loud at 88.2 kHz. Multiply the pulse by
  `ma.SR / 44100`, and compare the loudness at two sample rates.
- An implicit equation solved with a fixed number of Newton steps must be
  compared with its exact solution over the whole range of the controls: it
  can be right to 1e-14 nearly everywhere and wrong by volts on two samples,
  at a corner of the curve. Start on the right branch, and keep bounds
  (`effects/distortion/crossover-distortion-feedback.dsp`).
- A leading `:>` in parentheses (`(:> _)`) is a syntax error: write
  `(si.bus(n) :> _)`. `outputs` and `inputs` are keywords too.
- A phasor's wrap tested as `ph < ph'` never fires at an increment of 1
  (a rate equal to the sample rate): `ma.frac` keeps the phase at 0. Test
  the sum before the wrap, `ph' + inc >= 1`.
- To take a value from the host once, not on every sample (a voice handed
  the phase of a shared LFO), toggle a hidden control and read the value
  when it changes: `sync = t != t'; p0 = ba.if(sync, phaseIn, p)` in the
  recursion.
- A soundfile that is not in the repository renders silence: no soundfile
  example until one is added with a sound.
- A parameter named like a primitive (`floor`, `min`...) turns the function
  into a pattern rule ("pattern matching failed"); `pm` as a name clashes
  with the library prefix.
- `a, b = ...` is not valid Faust: split outputs with `_, !` and `!, _`.
- A slider used inside an `hgroup(...)` expression lands in that group: use
  path labels (`"h:Group/Label"`) to place it elsewhere.
- `fi.low_shelf` / `fi.high_shelf` (3rd order) raise white-noise peaks to
  about 2.2 even at 0 dB; first-order shelves do not.
- `ffunction`, `fconstant`, `fvariable`: `faust -lang cpp` accepts any C
  symbol, faustprobe only the libm functions it implements (`jn`, `erf`,
  `cbrt`, `hypot`... but not `expm1`, `log1p`, `rand`) and only
  `fSamplingFreq` and `count`. macOS has no `jnf`.
- `soundfile`: faustprobe never loads the file (it plays a built-in test
  sine), so `check.py` cannot prove a sound file loads: check it with
  `faust2sndfile`. The path in the `.dsp` is resolved from the working
  directory of the host, not from the `.dsp` folder.
- `faustprobe --freqresp` refuses a non-linear program: measure it with
  `--in sine:HZ` instead.
- `faustprobe --freqresp` finds a program with smoothed controls time-varying
  while they settle: give it `--settle 70000`.
- A published method can be patented, and the licence of an implementation does
  not change that. Look for the patent before writing an example, and leave the
  method out while it is in force: scattering delay networks (US 8,908,875) are
  absent from the corpus for this reason. Image sources and feedback delay
  networks cover the same ground.

## Check

```sh
scripts/check.py examples/effects/delays          # one folder
scripts/check.py examples/effects/delays/tape-echo.dsp
scripts/check.py --index --quiet                  # everything, rewrites index.jsonl
```

`check.py` compiles with `faust -lang cpp` (warnings are shown), reads the
inputs, outputs and controls with `faust -json` (both with `faust-rs` for a
file that declares `compiler "faust-rs"`, which only a primitive faust lacks
justifies), and renders one second with
`faustprobe --double` (white noise into effects, a note for `[nvoices:N]`
instruments, `gate=1` for a `gate` button). The render must be finite and
below a peak of 4.0. An instrument with a `gate` button then plays a note for
each value of its menus and checkboxes, once its smoothed controls have
settled: the first 20 ms may not peak more than 8 times above the rest (the
hardest attack of the corpus, a sampled hit, is at 4.6). An instrument with
`[nvoices:N]` also plays chords of four notes at velocity 127 in six registers,
which must peak below 1.0; one that reads a sound file is left out, because
faustprobe does not load it: `scripts/check_web.mjs --demo` lists it if it goes
above full scale. A file that fails,
warns or is silent is fixed before it is added. The one accepted warning is the
single-precision drift of `os.oscrs` inside a library function the example
exists to show (as in `reverbs/reverb-algorithm-selector.dsp`): its header must
say so. `faustprobe` measures more (`--describe`, `--freqresp`, `--sweep`):
use it when the behaviour matters (a filter's cutoff, a reverb's decay).

`check.py` renders at one rate, and moves no slider. For what it does not see,
a time written in samples, a control that clicks, a loop unstable at the end of
a slider, a setting at which the program falls silent, run the suites of
`faustcheck` on the files you wrote; the last section of `IDIOMS.md` says how,
and how to read the verdicts. An example that is corrected or rewritten is
compared with its previous version (`faustprobe --compare`), and its version
number goes up.

## Demo page

<https://sletz.github.io/faust-synthetic-data/> plays every example. It is
updated each time examples are added, changed or removed, in the same commit:

```sh
scripts/check.py --index --quiet  # first: the page lists what index.jsonl holds
scripts/build_web.py              # compiles the examples, writes web/catalog.json
scripts/check_web.mjs --demo      # renders what the page plays, writes web/levels.json
scripts/check_web.mjs             # compares the modules with faustprobe
scripts/build_web.py --check      # must say that web/ is up to date
```

The page is public as soon as `main` is pushed. An example that needs a special
sound at its input, or a line of advice, gets it in `web/demo.js`. A new category
gets a tab by itself; its title and its place among the tabs are at the top of
`web/app.js`.

Do not commit without an explicit request.
