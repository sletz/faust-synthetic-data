// Polyphonic pad with chorus and reverb
// An eight-voice pad: in each voice two sawtooth waves detuned in opposite
// directions and a pulse wave whose width is slowly modulated (PWM) go
// through a resonant low-pass filter with a slow envelope, under a slow
// amplitude envelope. The voices are summed, then a stereo chorus and a
// reverb, declared as the `effect` of the instrument, are applied once to the
// mix, as a polyphonic synthesizer does.
//
// Signal flow: voice: (saw -, saw +, PWM pulse) -> stereo mix -> resonant
//              low-pass (envelope) -> ADSR -> gain
//              effect: stereo chorus (two modulated delays) -> reverb mix
// Techniques: os.sawtooth, os.pulsetrain with an LFO on the duty cycle,
// fi.resonlp, en.adsr; the `effect` definition that a polyphonic
// architecture applies after the voice sum; a chorus written with de.fdelay
// and os.oscp (quadrature LFOs); re.zita_rev1_stereo for the reverb.

declare name "Poly Pad";
declare description "Eight-voice detuned saw and PWM pad with filter envelope, followed by a stereo chorus and reverb effect";
declare category "synthesizers/subtractive";
declare tags "pad, polyphonic, pwm, detune, chorus, reverb, effect";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 220, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

detune   = hslider("h:[0]Voice/[0]Detune [unit:cent]", 9, 0, 30, 0.1) : si.smoo;
pwmDepth = hslider("h:[0]Voice/[1]PWM Depth", 0.3, 0, 0.45, 0.01) : si.smoo;
pwmRate  = hslider("h:[0]Voice/[2]PWM Rate [unit:Hz]", 0.4, 0.05, 5, 0.01);
cutoff   = hslider("h:[0]Voice/[3]Cutoff [unit:Hz] [scale:log]", 1200, 100, 12000, 1) : si.smoo;
q        = hslider("h:[0]Voice/[4]Resonance", 1.5, 0.7, 8, 0.01) : si.smoo;
envAmt   = hslider("h:[0]Voice/[5]Filter Env [unit:oct]", 1.5, 0, 4, 0.01) : si.smoo;
attack   = hslider("h:[0]Voice/[6]Attack [unit:s]", 0.8, 0.01, 6, 0.01);
release  = hslider("h:[0]Voice/[7]Release [unit:s]", 1.5, 0.05, 8, 0.01);

chorusDepth = hslider("h:[1]Effect/[0]Chorus Depth [unit:ms]", 3, 0, 8, 0.1) : si.smoo;
chorusRate  = hslider("h:[1]Effect/[1]Chorus Rate [unit:Hz]", 0.5, 0.05, 4, 0.01);
reverbTime  = hslider("h:[1]Effect/[2]Reverb Time [unit:s]", 3, 0.5, 10, 0.1);
reverbMix   = hslider("h:[1]Effect/[3]Reverb Mix", 0.3, 0, 1, 0.01) : si.smoo;

cents(c) = 2 ^ (c / 1200);

// one voice, stereo: the detuned saws go to opposite sides
voice = left, right
with {
    sawLow  = os.sawtooth(freq * cents(-detune));
    sawHigh = os.sawtooth(freq * cents(detune));
    pulse   = os.pulsetrain(freq, 0.5 + pwmDepth * os.osc(pwmRate));
    filterEnv = en.adsr(attack * 1.5, 1, 0.5, release, gate);
    ampEnv    = en.adsr(attack, 1, 0.8, release, gate);
    fc = cutoff * 2 ^ (envAmt * filterEnv) : min(16000);
    shape(x) = x : fi.resonlp(fc, q, 1) : *(ampEnv * gain * 0.12);
    left  = (sawLow + 0.7 * pulse) : shape;
    right = (sawHigh + 0.7 * pulse) : shape;
};

process = voice;

// stereo chorus: each side delayed by a base time plus an LFO, the two
// LFOs a quarter of a cycle apart
chorus = par(c, 2, chorusSide(c))
with {
    maxDelay = 4096;
    chorusSide(c) = _ <: _, de.fdelay(maxDelay, delay(c)) :> *(0.7);
    delay(c) = (12 + chorusDepth * 0.5 * (1 + os.oscp(chorusRate, c * ma.PI / 2))) * ma.SR / 1000;
};

reverb = _, _ <: _, _, re.zita_rev1_stereo(30, 200, 6000, reverbTime, reverbTime * 0.8, 192000)
       : ro.interleave(2, 2) : par(c, 2, mix)
with { mix(dry, wet) = dry * (1 - reverbMix) + wet * reverbMix; };

effect = chorus : reverb;
