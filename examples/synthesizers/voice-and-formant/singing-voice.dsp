// Singing voice
// A polyphonic singer built on the source-filter formant model of the
// physical modeling library: a sawtooth (mixed with breath noise for the
// fricative part) excites a bank of five formant band-pass filters whose
// data cover five voice types, from bass to soprano. A singer's vibrato
// fades in after the attack, with a little random pitch drift, and the vowel
// can be changed or swept while the note sounds.
//
// Signal flow: freq * (1 + delayed vibrato + drift) -> pm.SFFormantModelBP
//              (sawtooth + noise -> 5 formant band-pass filters)
//              -> * ADSR envelope -> tanh limiter -> voice level -> output
// Techniques: pm.SFFormantModelBP, vibrato faded in with en.asr, slow random
// pitch drift (held noise smoothed by si.smooth), en.adsr, si.smoo on the
// vowel, nentry with a menu for the voice type, ma.tanh as a limiter.

declare name "Singing Voice";
declare description "Polyphonic formant singer with five voice types, vowel control and delayed vibrato";
declare category "synthesizers/voice-and-formant";
declare tags "voice, singing, formant, vowel, vibrato, physmodels";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq   = hslider("freq [unit:Hz]", 220, 50, 1200, 0.01);
gain   = hslider("gain", 0.6, 0, 1, 0.01);
gate   = button("gate");
voiceType = nentry("[0]Voice Type [style:menu{'Alto':0;'Bass':1;'Countertenor':2;'Soprano':3;'Tenor':4}]", 4, 0, 4, 1);
vowel     = hslider("[1]Vowel [style:knob]", 0, 0, 4, 0.01) : si.smoo;   // a e i o u
fricative = hslider("[2]Breathiness", 0.05, 0, 1, 0.01) : si.smoo;
vibRate   = hslider("[3]Vibrato Rate [unit:Hz]", 5.5, 3, 8, 0.01);
vibDepth  = hslider("[4]Vibrato Depth [unit:st]", 0.4, 0, 2, 0.01);
vibDelay  = hslider("[5]Vibrato Delay [unit:s]", 0.5, 0, 2, 0.01);

// vibrato grows after the attack and goes away with the note
vibratoAmount = en.asr(vibDelay + 0.01, 1, 0.1, gate) * vibDepth;
// random pitch drift in semitones: noise held 3 times a second, then smoothed
drift = no.noise : ba.latch(os.lf_imptrain(3)) : si.smooth(ba.tau2pole(0.1)) : *(0.05);
pitch = freq * ba.semi2ratio(vibratoAmount * os.osc(vibRate) + drift);

envelope = en.adsr(0.08, 0.15, 0.85, 0.3, gate);

// the formant bank is not normalized: its level changes a lot with the voice
// type, the vowel and the pitch (up to about 9 for gain = 1), hence the low
// gain and the tanh limiter. One voice then comes close to 1: the last gain
// leaves room for the other notes of a chord
process = pm.SFFormantModelBP(voiceType, vowel, fricative, pitch, gain * envelope)
        : *(0.1) : ma.tanh : *(0.25);
