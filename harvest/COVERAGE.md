# Coverage of the corpus against Powered by Faust

Written by `scripts/harvest.py` on 2026-12-25. Entries in the state: 505, repositories scanned with .dsp files: 323. Examples in the corpus: 250.

The projects are a source of ideas, never of code: write new, original examples for the gaps below, following AGENTS.md.

## Categories

Projects whose text or code points to the category, against examples in it. The categories with the most projects per example come first.

| category | projects | examples | projects per example |
| :--- | ---: | ---: | ---: |
| `synthesizers/oscillators` | 199 | 11 | 18.1 |
| `interfaces` | 200 | 14 | 14.3 |
| `effects/delays` | 132 | 10 | 13.2 |
| `analysis` | 91 | 7 | 13.0 |
| `effects/filters-and-eq` | 134 | 13 | 10.3 |
| `effects/reverbs` | 133 | 13 | 10.2 |
| `effects/dynamics` | 118 | 12 | 9.8 |
| `control` | 152 | 16 | 9.5 |
| `effects/amps-and-pedals` | 85 | 10 | 8.5 |
| `synthesizers/drums` | 52 | 6 | 8.7 |
| `effects/distortion` | 73 | 11 | 6.6 |
| `effects/modulation` | 65 | 10 | 6.5 |
| `effects/spectral` | 41 | 6 | 6.8 |
| `synthesizers/fm-and-pm` | 39 | 7 | 5.6 |
| `spatial` | 43 | 8 | 5.4 |
| `utilities` | 47 | 10 | 4.7 |
| `effects/pitch-and-time` | 26 | 6 | 4.3 |
| `synthesizers/subtractive` | 28 | 7 | 4.0 |
| `synthesizers/additive-and-organ` | 28 | 7 | 4.0 |
| `physical-models/strings` | 32 | 9 | 3.6 |
| `physical-models/percussion-modal` | 37 | 11 | 3.4 |
| `physical-models/winds-and-brass` | 21 | 6 | 3.5 |
| `generative` | 26 | 10 | 2.6 |
| `synthesizers/granular` | 12 | 5 | 2.4 |
| `synthesizers/voice-and-formant` | 14 | 6 | 2.3 |
| `effects/lo-fi` | 12 | 6 | 2.0 |
| `synthesizers/wavetable` | 9 | 6 | 1.5 |
| `physical-models/mass-interaction` | 8 | 7 | 1.1 |

## Library functions used by projects and absent from the corpus

| function | projects | examples |
| :--- | ---: | ---: |
| `no.lfnoise` | 13 | 0 |
| `os.oscrs` | 13 | 0 |
| `os.oscrc` | 9 | 0 |
| `aa.clip` | 8 | 0 |
| `no.lfnoise0` | 7 | 0 |
| `fi.notchw` | 5 | 0 |
| `ef.cubicnl_nodc` | 5 | 0 |
| `co.FFcompressor_N_chan` | 5 | 0 |
| `pm.chain` | 5 | 0 |
| `pm.endChain` | 5 | 0 |
| `pm.out` | 5 | 0 |
| `dm.flanger_demo` | 5 | 0 |
| `fi.zero` | 5 | 0 |
| `ba.parallelMin` | 5 | 0 |
| `co.uk` | 5 | 0 |
| `ba.slidingRMS` | 5 | 0 |
| `os.hsp_phasor` | 4 | 0 |
| `ba.counter` | 4 | 0 |
| `ba.pulse_countup_loop` | 4 | 0 |
| `de.fdelay2` | 4 | 0 |
| `no.sparse_noise` | 4 | 0 |
| `co.peak_compression_gain_N_chan_db` | 4 | 0 |
| `it.remap` | 4 | 0 |
| `ma.fabs` | 4 | 0 |
| `ba.slidingSump` | 4 | 0 |
| `ma.MIN` | 4 | 0 |
| `pf.flanger_mono` | 4 | 0 |
| `os.lf_rawsaw` | 4 | 0 |
| `os.lf_pulsetrain` | 4 | 0 |
| `os.lf_trianglepos` | 4 | 0 |
| `pm.strikeModel` | 4 | 0 |
| `fi.TF2` | 4 | 0 |
| `ba.bpf` | 4 | 0 |
| `ef.gate_gain_mono` | 4 | 0 |
| `sp.stereoize` | 4 | 0 |
| `fi.tf2s` | 4 | 0 |
| `ve.korg35LPF` | 4 | 0 |
| `an.analyzer` | 4 | 0 |
| `ba.lin2LogGain` | 4 | 0 |
| `co.RMS_FBFFcompressor_N_chan` | 4 | 0 |
| `ve.moog_vcf_2b` | 4 | 0 |
| `de.fdelay3` | 3 | 0 |
| `en.arfe` | 3 | 0 |
| `qu.quantize` | 3 | 0 |
| `fi.bandstop` | 3 | 0 |
| `fi.ffbcombfilter` | 3 | 0 |
| `fi.lowpass3e` | 3 | 0 |
| `ba.samp2sec` | 3 | 0 |
| `pm.clarinetModel` | 3 | 0 |
| `an.peak_envelope` | 3 | 0 |
| `ma.MAX` | 3 | 0 |
| `ef.dryWetMixer` | 3 | 0 |
| `pm.nylonGuitar` | 3 | 0 |
| `so.loop` | 3 | 0 |
| `hy.ja_processor` | 3 | 0 |
| `re.fdnrev0` | 3 | 0 |
| `ba.line` | 3 | 0 |
| `pm.basicBlock` | 3 | 0 |
| `no.pink_filter` | 3 | 0 |
| `pm.impulseExcitation` | 3 | 0 |

## Techniques

| technique | projects | examples |
| :--- | ---: | ---: |
| recursion (~) | 212 | 145 |
| delay (@) | 96 | 19 |
| rdtable | 51 | 12 |
| rwtable | 16 | 4 |
| waveform | 26 | 4 |
| soundfile | 11 | 2 |
| ondemand | 1 | 4 |
| par/seq/sum/prod | 171 | 121 |
| pattern matching (case) | 8 | 4 |
| with block | 247 | 188 |
| letrec | 17 | 1 |
| environment | 22 | 6 |
| polyphony (nvoices) | 18 | 66 |
| effect definition | 23 | 7 |
| MIDI metadata | 44 | 70 |
| sensor metadata (acc/gyr) | 12 | 2 |
| hardware metadata | 8 | 2 |
| bargraph | 92 | 43 |
| attach | 64 | 29 |
| ffunction/fvariable | 31 | 1 |
| route | 15 | 1 |

## Scanned in the last run

(nothing new)
