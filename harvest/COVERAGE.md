# Coverage of the corpus against Powered by Faust

Written by `scripts/harvest.py` on 2026-12-19. Entries in the state: 505, repositories scanned with .dsp files: 323. Examples in the corpus: 186.

The projects are a source of ideas, never of code: write new, original examples for the gaps below, following AGENTS.md.

## Categories

Projects whose text or code points to the category, against examples in it. The categories with the most projects per example come first.

| category | projects | examples | projects per example |
| :--- | ---: | ---: | ---: |
| `synthesizers/oscillators` | 199 | 7 | 28.4 |
| `interfaces` | 200 | 9 | 22.2 |
| `effects/delays` | 132 | 6 | 22.0 |
| `control` | 152 | 8 | 19.0 |
| `effects/reverbs` | 133 | 7 | 19.0 |
| `effects/filters-and-eq` | 134 | 8 | 16.8 |
| `effects/dynamics` | 118 | 8 | 14.8 |
| `analysis` | 91 | 7 | 13.0 |
| `effects/amps-and-pedals` | 85 | 7 | 12.1 |
| `effects/modulation` | 65 | 6 | 10.8 |
| `effects/distortion` | 73 | 7 | 10.4 |
| `synthesizers/drums` | 52 | 6 | 8.7 |
| `utilities` | 47 | 6 | 7.8 |
| `effects/spectral` | 41 | 6 | 6.8 |
| `synthesizers/fm-and-pm` | 39 | 6 | 6.5 |
| `physical-models/percussion-modal` | 37 | 6 | 6.2 |
| `spatial` | 43 | 8 | 5.4 |
| `physical-models/strings` | 32 | 6 | 5.3 |
| `synthesizers/subtractive` | 28 | 6 | 4.7 |
| `synthesizers/additive-and-organ` | 28 | 6 | 4.7 |
| `effects/pitch-and-time` | 26 | 6 | 4.3 |
| `physical-models/winds-and-brass` | 21 | 6 | 3.5 |
| `generative` | 26 | 8 | 3.2 |
| `synthesizers/granular` | 12 | 5 | 2.4 |
| `synthesizers/voice-and-formant` | 14 | 6 | 2.3 |
| `effects/lo-fi` | 12 | 6 | 2.0 |
| `synthesizers/wavetable` | 9 | 6 | 1.5 |
| `physical-models/mass-interaction` | 8 | 7 | 1.1 |

## Library functions used by projects and absent from the corpus

| function | projects | examples |
| :--- | ---: | ---: |
| `os.phasor` | 25 | 0 |
| `ba.sec2samp` | 22 | 0 |
| `fi.dcblockerat` | 20 | 0 |
| `de.sdelay` | 20 | 0 |
| `de.fdelay4` | 20 | 0 |
| `an.amp_follower` | 19 | 0 |
| `ma.decimal` | 18 | 0 |
| `fi.allpass_comb` | 17 | 0 |
| `co.compressor_stereo` | 17 | 0 |
| `fi.tf1` | 16 | 0 |
| `fi.iir` | 16 | 0 |
| `co.compressor_mono` | 15 | 0 |
| `an.amp_follower_ud` | 15 | 0 |
| `ba.bypass1` | 15 | 0 |
| `ba.pulse` | 14 | 0 |
| `no.lfnoise` | 13 | 0 |
| `os.oscsin` | 13 | 0 |
| `os.oscrs` | 13 | 0 |
| `ma.EPSILON` | 12 | 0 |
| `ma.neg` | 12 | 0 |
| `os.lf_squarewave` | 11 | 0 |
| `fi.filterbank` | 11 | 0 |
| `os.sinwaveform` | 11 | 0 |
| `ve.moog_vcf` | 10 | 0 |
| `ba.countup` | 9 | 0 |
| `co.limiter_1176_R4_mono` | 9 | 0 |
| `os.oscrc` | 9 | 0 |
| `re.jpverb` | 9 | 0 |
| `pf.phaser2_stereo` | 9 | 0 |
| `os.lf_saw` | 9 | 0 |
| `si.lag_ud` | 8 | 0 |
| `pm.djembe` | 8 | 0 |
| `aa.clip` | 8 | 0 |
| `ba.pulsen` | 7 | 0 |
| `ef.echo` | 7 | 0 |
| `re.greyhole` | 7 | 0 |
| `co.limiter_1176_R4_stereo` | 7 | 0 |
| `fi.fb_fcomb` | 7 | 0 |
| `no.lfnoise0` | 7 | 0 |
| `fi.fir` | 7 | 0 |
| `ef.gate_stereo` | 7 | 0 |
| `fi.allpass_fcomb` | 7 | 0 |
| `os.hs_phasor` | 7 | 0 |
| `re.dattorro_rev` | 7 | 0 |
| `fi.tf22t` | 7 | 0 |
| `os.osccos` | 7 | 0 |
| `ba.pianokey2hz` | 7 | 0 |
| `dm.zita_light` | 7 | 0 |
| `en.are` | 6 | 0 |
| `pf.phaser2_mono` | 6 | 0 |
| `os.lf_squarewavepos` | 6 | 0 |
| `pf.flanger_stereo` | 6 | 0 |
| `os.osci` | 6 | 0 |
| `dm.freeverb_demo` | 6 | 0 |
| `ef.speakerbp` | 6 | 0 |
| `pm.ks` | 6 | 0 |
| `dm.zita_rev1` | 6 | 0 |
| `fi.spectral_tilt` | 6 | 0 |
| `ba.countdown` | 5 | 0 |
| `os.impulse` | 5 | 0 |

## Techniques

| technique | projects | examples |
| :--- | ---: | ---: |
| recursion (~) | 212 | 118 |
| delay (@) | 96 | 15 |
| rdtable | 51 | 8 |
| rwtable | 16 | 4 |
| waveform | 26 | 2 |
| soundfile | 11 | 0 |
| ondemand | 1 | 0 |
| par/seq/sum/prod | 171 | 88 |
| pattern matching (case) | 8 | 0 |
| with block | 247 | 148 |
| letrec | 17 | 0 |
| environment | 22 | 0 |
| polyphony (nvoices) | 18 | 52 |
| effect definition | 23 | 5 |
| MIDI metadata | 44 | 55 |
| sensor metadata (acc/gyr) | 12 | 1 |
| hardware metadata | 8 | 1 |
| bargraph | 92 | 33 |
| attach | 64 | 20 |
| ffunction/fvariable | 31 | 0 |
| route | 15 | 0 |

## Scanned in the last run

(nothing new)
