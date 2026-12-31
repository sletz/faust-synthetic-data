# faust-synthetic-data

A seed corpus of Faust programs, sorted by category, from which synthetic Faust
data can be generated: code with its description, variations of a program,
question and answer pairs, explanations, translations between styles.

Every example is a complete, commented `.dsp` file that compiles with the
reference compiler and renders a finite, audible signal (`scripts/check.py`).

**[Play the examples in your browser](https://sletz.github.io/faust-synthetic-data/)**,
with their controls and their source.

## Categories

The categories are drawn from the projects listed on
[Powered by Faust](https://faust.grame.fr/community/powered-by-faust/), sorted
by what the DSP does rather than by what the project is.
[CATEGORIES.md](CATEGORIES.md) explains each one and the projects that call
for it.

```
examples/
├── effects/
│   ├── delays            echoes, tape and analog delays, ping-pong, multi-tap
│   ├── reverbs           Schroeder, FDN, plate, spring, shimmer
│   ├── modulation        chorus, flanger, phaser, tremolo, rotary speaker
│   ├── distortion        waveshapers, clippers, fuzz, wavefolders
│   ├── amps-and-pedals   amp chains, cabinets, wah, pedal circuits
│   ├── filters-and-eq    biquads, SVF, ladder, parametric and graphic EQs
│   ├── dynamics          compressors, limiters, gates, multiband, de-essers
│   ├── pitch-and-time    pitch shifters, harmonizers, loopers, freezers
│   ├── spectral          vocoders, filter banks, frequency shifters
│   └── lo-fi             bit crushers, vintage samplers, vinyl and tape noise
├── synthesizers/
│   ├── oscillators       band-limited waves, sync, noise colors, LFOs
│   ├── subtractive       virtual analog mono and poly synths
│   ├── fm-and-pm         FM operators and algorithms, phase distortion
│   ├── additive-and-organ  organs, additive spectra, bells, drones
│   ├── wavetable         tables, morphing, scanning, waveshaping synthesis
│   ├── drums             kick, snare, hats, clap, drum machine
│   ├── granular          grains from buffers and live input
│   └── voice-and-formant formant, vowel and choir synthesis
├── physical-models/
│   ├── strings           Karplus-Strong, waveguides, bowed and struck strings
│   ├── winds-and-brass   flute, clarinet, brass, trombone
│   ├── percussion-modal  bells, bars, plates, membranes
│   └── mass-interaction  mass-spring networks
├── spatial               panning, mid/side, Ambisonics, binaural, Doppler
├── control               envelopes, LFOs, sequencers, arpeggiators
├── analysis              meters, loudness, pitch and onset detection
├── generative            feedback systems, chaos, coupled oscillators
├── utilities             mixers, crossfaders, routing, test signals
└── interfaces            UI and MIDI metadata, polyphony, sensors, hardware
```

## Format of an example

Each file starts with a comment that says, in plain English, what the program
does, its signal flow and the techniques it uses, then the standard
declarations, including two specific to this corpus:

```faust
declare name "Tape Echo";
declare description "Tape-style echo with wow, flutter and a darkening, saturating feedback loop";
declare category "effects/delays";
declare tags "delay, echo, tape, feedback, wow, flutter, saturation";
declare author "faust-synthetic-data";
declare license "MIT";
```

The rules for writing an example are in [AGENTS.md](AGENTS.md), and
[IDIOMS.md](IDIOMS.md) shows how to write idiomatic Faust: each idiom has the
form to write, the form it replaces and what differs between the two, checked by
the compilers.

## Check and index

```sh
scripts/check.py                      # every example
scripts/check.py examples/spatial     # one folder
scripts/check.py --index --quiet      # check everything and rewrite index.jsonl
```

`check.py` needs `faust` and `faustprobe` in the `PATH`. For each file it
compiles with `faust -lang cpp`, reads its inputs, outputs and controls with
`faust -json`, and renders one second with `faustprobe --double` (white noise
into effects, a note for polyphonic instruments, `gate=1` for a `gate`
button). It then plays each instrument with every choice of its menus, and
fails when the first 20 ms of a note peak more than 8 times above the rest.
A polyphonic instrument also plays loud chords of four notes, which must stay
below 0 dBFS.
`index.jsonl` holds one line per example: path, category, name,
description, tags, license, number of inputs and outputs, controls.

```sh
scripts/check_idioms.py               # the programs of IDIOMS.md
scripts/check_idioms.py --index       # check them and rewrite idioms.jsonl
```

`check_idioms.py` needs `faust-rs` too. It compiles each program with both
compilers and compares the two forms of an idiom sample by sample. `idioms.jsonl`
holds one line per idiom: title, section, reason, the programs under their labels
(`write`, `instead`, `wrong`, `fails`) and the examples that use it.

## The demo page

[The page](https://sletz.github.io/faust-synthetic-data/) of `web/` runs every
example, compiled to WebAssembly. An instrument plays a phrase or the notes of
the keyboard, an effect receives a loop, the microphone or a file of yours. After
adding or changing an example, and `check.py --index`:

```sh
scripts/build_web.py              # compile them again (about 5 s)
scripts/check_web.mjs --demo      # render what the page plays, set its levels
scripts/check_web.mjs             # compare the modules with faustprobe
python3 -m http.server            # then open http://localhost:8000/web/
```

`build_web.py --check` says what is out of date. `web/demo.js` decides what each
program plays (the phrase of an instrument, the sound sent to an effect) and
`scripts/make_web_sounds.py` renders these loops with programs of the corpus.
GitHub Pages publishes the `main` branch as it is: the compiled files are in the
repository.

## Generating data from the seeds

Some ways to turn the seeds into training data:

- **description → code**: the header comment and `description` are the
  prompt, the code the answer;
- **code → explanation**: the reverse, or questions on one part of the code
  (what does this `with` block compute, why this `si.smoo`);
- **variations**: change a parameter range, a topology (mono to stereo, one
  more band, more voices), the library function used, or rewrite a library
  call from the primitives and the reverse, then check the result with
  `scripts/check.py`;
- **rewrites**: the pairs of `idioms.jsonl`, and other programs rewritten the
  same way; `faustprobe --compare` tells whether the sound is the same;
- **repairs**: break an example (wrong argument order, a missing `~`, a
  signal count mismatch), keep the compiler's error, and pair it with the
  fix;
- **measurements**: pair a program with what `faustprobe` measures on it
  (frequency response, decay time, loudness, pitch).

Every generated program should go through `scripts/check.py` before it is
kept.

## Growing with Powered by Faust

`scripts/harvest.py` follows the projects added to the
[Powered by Faust](https://faust.grame.fr/community/powered-by-faust/) page:
it scans the Faust code of each new project (without keeping it), records
which library functions and techniques it uses in `harvest/projects.jsonl`,
and writes `harvest/COVERAGE.md`, the list of what the projects use and the
corpus does not cover yet. New examples are then written for these gaps, as
original code; see [AGENTS.md](AGENTS.md).

```sh
scripts/harvest.py --dry-run     # what the next run would scan
scripts/harvest.py --new-only    # the entries added to the page since the last run
scripts/harvest.py --limit 30    # the new entries, then the backlog up to 30
scripts/harvest.py --report-only # rewrite COVERAGE.md after adding examples
```

## License

The examples are under the MIT license unless their header says otherwise
(an example that uses a GPL or LGPL library function takes that license). The
demo page includes [faustwasm](https://github.com/grame-cncm/faustwasm)
(`web/faustwasm/`), under the LGPL 2.1.
