# Categories

The categories come from the projects listed on
[Powered by Faust](https://faust.grame.fr/community/powered-by-faust/)
(about 350 projects, read on 2026-12-19). That page sorts projects by what
they are (hardware, plugins, web apps, research...); this corpus sorts
programs by what the DSP does, so each category below says which kinds of
projects on the page call for it. Keyword counts over the page gave the
weight of each theme: reverb (185 mentions), EQ (174), filter (158), delay
(119), guitar (101), drum (99), MIDI (100), meter (102), oscillator (69), FM
(68), compressor (66), feedback (60), tape (52), organ (42), chorus (39),
physical model (30), phaser (30), ambisonics (25), modal (23), granular (15),
vocoder (14), waveguide (14), sonification (15).

Each folder holds 5 to 9 examples that cover its field: the textbook
algorithms first, then less common variants.

## effects/

| folder | what goes in it | projects on the page that call for it |
| :--- | :--- | :--- |
| `delays` | echoes, tape and analog delays, ping-pong, multi-tap, modulated and retro delays | EchoPlex EP4, Echoplex EP-3 simulator, LR_Delay, SNES Echo Simulator, 23Tape, EchoMatrix |
| `reverbs` | Schroeder, Freeverb-style, FDN, Dattorro plate, spring, shimmer, early reflections | fverb, KBVerb, AFDN-reverb, RCVerb, ReverbZen, 6171_reverb, Satuverb, Verber |
| `modulation` | chorus, flanger, phaser, tremolo, vibrato, rotary speaker, ring modulation, auto-pan | Stone phaser, Leslie speaker simulator, Coral Ensemble, Pulsar, Dataforte pedals |
| `distortion` | waveshapers, soft and hard clipping, tube and diode models, fuzz, rectifiers, anti-aliased clipping | Screamer, CollisionDrive, MetalTone, Temper, Tumult, Bass Preamp Drive |
| `amps-and-pedals` | guitar and bass amp chains, cabinet simulation, wah, tone stacks, complete pedal circuits | Guitarix, GxPlugins, Swanky Amp, tamgamp, Kapitonov Plugins Pack, Faust Amp Lab, Stompbox, DSPedal, Hothouse |
| `filters-and-eq` | biquads, state-variable and ladder filters, parametric, shelving, graphic and Pultec-style EQs, crossovers, comb and formant filters | Pult EQ, CalrecEQ, EQUIS, Fadeli, master_me |
| `dynamics` | compressors, limiters, gates, expanders, transient shapers, multiband, de-essers, ducking, level riders | 1176A, LA500A, limiterStereo, LazyLimiter, master_me, Level Rider, Whetstone, DuckingSpace |
| `pitch-and-time` | pitch shifters, harmonizers, freezers, loopers, beat repeaters, doublers, granular delays | DeLooper, SuperBeatRepeater, SuperCutSequencer, DoubleTracker, Slowmo, VoiceOfFaust |
| `spectral` | vocoders, filter-bank processing, spectral tilt and shaping, resonators | Vocoder App, MBStereophony, Elastic Overtones Organ |
| `lo-fi` | bit crushing, sample-rate reduction, vintage samplers and consoles, wow and noise | Digitrack 96, DigiPhrase '96, SNES echo, bitDSP, The Lost Amiga Tunes |

## synthesizers/

| folder | what goes in it | projects |
| :--- | :--- | :--- |
| `oscillators` | band-limited saw, square, triangle, PolyBLEP, hard sync, noise colors, LFO shapes, chip-tune waves | squares-and-circles, Organelle, polyBLEP HOLE, faust-tx81z |
| `subtractive` | monophonic and polyphonic virtual analog synths, acid bass, pads, string machines | Faug, M0SS-101, string-machine, Acidwerk, OneTrick, Stray, Sorcer |
| `fm-and-pm` | two- and four-operator FM, feedback FM, phase modulation, phase distortion | faust-tx81z, faust-fablesynth, FM1, Halden 6 |
| `additive-and-organ` | drawbar and tonewheel organs, additive spectra, bells, harmonic drones | Foo YC20, Elastic Overtones Organ, superclav, PureTones, Tambura |
| `wavetable` | wavetables built with `rdtable`, morphing, scanning, waveshaping synthesis | Web Synth, kromosynth, Synthlet |
| `drums` | kick, snare, hi-hat, clap, toms, 808-style voices, a small drum machine | drumbox, Drty Drums, drumvoice, Drum Module, faustdrumseq, Lino Drum |
| `granular` | granular synthesis from internal buffers and live input, clouds, textures | Granola, Interactive Granular Texture Synthesiser, Live concatenative granular processing |
| `voice-and-formant` | formant and vowel synthesis, choir, singing voice, speech-like sounds | Cantor Digitalis, MUSS3640 Vocal Synthesiser, VoiceOfFaust, Songmouth |

## physical-models/

| folder | what goes in it | projects |
| :--- | :--- | :--- |
| `strings` | Karplus-Strong, digital waveguides, plucked, struck and bowed strings, sympathetic strings | Karpsichord, Nylon, moForte Guitar, GeoShred, Tambura, Plucked Struck Blown |
| `winds-and-brass` | flute, clarinet, saxophone, brass and trombone models | Zen Flute, Trombone Simulator, The KeyWI, Plucked Struck Blown |
| `percussion-modal` | modal synthesis: bells, bars, marimba, membranes, plates, resonant bodies | modalsynth, Resonance Lab, mesh2audio, Chime Garden |
| `mass-interaction` | mass-spring networks, strings and membranes from masses, interaction forces | Faust Mass-Interaction, ForceHost, MaxDoF |

## other top-level folders

| folder | what goes in it | projects |
| :--- | :--- | :--- |
| `spatial` | panning laws, stereo width, mid/side, Ambisonics encoding and decoding, binaural cues, Doppler, multichannel and wave-field arrays | Ambitools, HOA Library, SC-HOA, abclib, teensy-wfs, EnvelopForLive, The Spatbox |
| `control` | envelopes, LFOs, step sequencers, clocks and dividers, arpeggiators, sample and hold, portamento, smoothing | faustdrumseq, MidiClockClick, Sputter, TR8CK, Typebeat, Counter |
| `analysis` | level and peak meters, loudness, envelope followers, pitch detection, tuners, onset detection, correlation, spectrum bargraphs | master_me, lcrmeter, ToneScope, EarTone Toolbox, Sonification |
| `generative` | feedback systems, chaotic maps and oscillators, coupled oscillators, random walks, self-playing and ambient patches, sonification | Audible Ecosystemics, RITI, LISTEN, Kuroscillators, ambient.garden, Teasynth, weather_organ, Plant orchestra |
| `utilities` | mixers, crossfaders, routing matrices, DC blockers, gain staging, test signals, oversampling | Mixer4x, XYMatrix, Panoramix, studiox-switcher, Faust DSP Testbench |
| `interfaces` | UI metadata, MIDI mapping, polyphony and `effect`, sensors (accelerometer, gyroscope), hardware knob conventions, bargraphs, soundfiles | SmartFaust, OWL, Daisy, Bela, MOD, faust2smartphone, Organelle |
