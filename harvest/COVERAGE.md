# Coverage of the corpus against Powered by Faust

Written by `scripts/harvest.py` on 2026-12-31. Entries in the state: 541, repositories scanned with .dsp files: 351. Examples in the corpus: 269.

The projects are a source of ideas, never of code: write new, original examples for the gaps below, following AGENTS.md.

## Categories

Projects whose text or code points to the category, against examples in it. The categories with the most projects per example come first.

| category | projects | examples | projects per example |
| :--- | ---: | ---: | ---: |
| `synthesizers/oscillators` | 224 | 11 | 20.4 |
| `interfaces` | 219 | 14 | 15.6 |
| `effects/delays` | 144 | 11 | 13.1 |
| `analysis` | 95 | 8 | 11.9 |
| `effects/dynamics` | 126 | 12 | 10.5 |
| `effects/reverbs` | 143 | 14 | 10.2 |
| `control` | 168 | 18 | 9.3 |
| `effects/filters-and-eq` | 146 | 16 | 9.1 |
| `synthesizers/drums` | 58 | 6 | 9.7 |
| `effects/amps-and-pedals` | 94 | 11 | 8.5 |
| `effects/modulation` | 72 | 10 | 7.2 |
| `effects/spectral` | 43 | 6 | 7.2 |
| `effects/distortion` | 80 | 13 | 6.2 |
| `synthesizers/fm-and-pm` | 39 | 7 | 5.6 |
| `effects/pitch-and-time` | 32 | 6 | 5.3 |
| `utilities` | 48 | 10 | 4.8 |
| `spatial` | 45 | 10 | 4.5 |
| `synthesizers/subtractive` | 32 | 7 | 4.6 |
| `synthesizers/additive-and-organ` | 32 | 8 | 4.0 |
| `physical-models/percussion-modal` | 44 | 12 | 3.7 |
| `physical-models/strings` | 35 | 10 | 3.5 |
| `physical-models/winds-and-brass` | 22 | 8 | 2.8 |
| `generative` | 27 | 11 | 2.5 |
| `effects/lo-fi` | 14 | 6 | 2.3 |
| `synthesizers/granular` | 12 | 5 | 2.4 |
| `synthesizers/voice-and-formant` | 14 | 6 | 2.3 |
| `synthesizers/wavetable` | 9 | 6 | 1.5 |
| `physical-models/mass-interaction` | 9 | 7 | 1.3 |

## Library functions used by projects and absent from the corpus

| function | projects | examples |
| :--- | ---: | ---: |
| `no.lfnoise` | 13 | 0 |
| `os.oscrs` | 13 | 0 |
| `os.oscrc` | 9 | 0 |
| `aa.clip` | 9 | 0 |
| `no.lfnoise0` | 7 | 0 |
| `ef.cubicnl_nodc` | 5 | 0 |
| `co.FFcompressor_N_chan` | 5 | 0 |
| `pm.chain` | 5 | 0 |
| `pm.endChain` | 5 | 0 |
| `pm.out` | 5 | 0 |
| `si.dot` | 5 | 0 |
| `dm.flanger_demo` | 5 | 0 |
| `fi.zero` | 5 | 0 |
| `os.lf_pulsetrain` | 5 | 0 |
| `ba.parallelMin` | 5 | 0 |
| `co.uk` | 5 | 0 |
| `ba.slidingRMS` | 5 | 0 |
| `os.hsp_phasor` | 4 | 0 |
| `ba.counter` | 4 | 0 |
| `ba.pulse_countup_loop` | 4 | 0 |
| `de.fdelay2` | 4 | 0 |
| `co.peak_compression_gain_N_chan_db` | 4 | 0 |
| `it.remap` | 4 | 0 |
| `ma.deg2rad` | 4 | 0 |
| `ma.fabs` | 4 | 0 |
| `ba.slidingSump` | 4 | 0 |
| `ma.MIN` | 4 | 0 |
| `pf.flanger_mono` | 4 | 0 |
| `no.pink_filter` | 4 | 0 |
| `dm.dattorro_rev_demo` | 4 | 0 |
| `pm.marimba` | 4 | 0 |
| `pm.strikeModel` | 4 | 0 |
| `fi.TF2` | 4 | 0 |
| `ef.gate_gain_mono` | 4 | 0 |
| `sp.stereoize` | 4 | 0 |
| `fi.tf2s` | 4 | 0 |
| `ba.lin2LogGain` | 4 | 0 |
| `co.RMS_FBFFcompressor_N_chan` | 4 | 0 |
| `ve.moog_vcf_2b` | 4 | 0 |
| `en.arfe` | 3 | 0 |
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
| `re.fdnrev0` | 3 | 0 |
| `ba.line` | 3 | 0 |
| `pm.basicBlock` | 3 | 0 |
| `pm.impulseExcitation` | 3 | 0 |
| `ro.cross2` | 3 | 0 |
| `de.fdelay1a` | 3 | 0 |
| `ba.parallelMax` | 3 | 0 |
| `ma.fmax` | 3 | 0 |
| `ma.rad2deg` | 3 | 0 |
| `ef.echo1s` | 3 | 0 |

## Techniques

| technique | projects | examples |
| :--- | ---: | ---: |
| recursion (~) | 231 | 152 |
| delay (@) | 100 | 20 |
| rdtable | 53 | 13 |
| rwtable | 16 | 5 |
| waveform | 27 | 4 |
| soundfile | 12 | 2 |
| ondemand | 3 | 6 |
| par/seq/sum/prod | 186 | 134 |
| pattern matching (case) | 8 | 4 |
| with block | 271 | 206 |
| letrec | 17 | 1 |
| environment | 22 | 10 |
| polyphony (nvoices) | 24 | 71 |
| effect definition | 32 | 7 |
| MIDI metadata | 55 | 75 |
| sensor metadata (acc/gyr) | 12 | 2 |
| hardware metadata | 8 | 2 |
| bargraph | 106 | 46 |
| attach | 76 | 32 |
| ffunction/fvariable | 32 | 1 |
| route | 17 | 1 |

## Scanned in the last run

(nothing new)
