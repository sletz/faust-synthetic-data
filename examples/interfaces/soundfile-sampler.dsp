// Multisample sampler with the soundfile primitive
// A polyphonic sampler that plays a recorded sound file, with a shared
// reverb as its `effect`. The file sounds/arpeggio.wav (made by
// sounds/make-sounds.py) holds four plucked notes, A3, C#4, E4 and A4, in
// four equal slots: the sampler treats them as the four zones of a
// multisample. A key plays the zone whose root is nearest and transposes it
// by resampling, so no note is shifted by more than two semitones.
//
//   soundfile("label [url:{'path'}]", n)
// is a primitive with two inputs, the part number (several files can be
// listed in the url, separated by ';') and the read index in frames, and
// 2 + n outputs: the length of the part in frames, its sample rate, and n
// channels. The architecture loads the file at initialization (a missing
// file gives 1024 silent frames). Reading past the end returns the last
// frame. The index is an integer: fractional positions are interpolated
// by reading two neighbouring frames. The path is relative: the C++
// architectures (SoundUI, libsndfile) resolve it from the working
// directory or from a sound directory given by the host, and the scripts
// that embed sound files (faust2caqt -soundfile, faust2juce, faust2daisy)
// take it from the folder of the .dsp file.
//
// Lengths and rates are read from the file, not assumed: a zone is a
// quarter of the file, and the playback increment includes the ratio of
// the file rate to the host rate, so a 44.1 kHz file plays in tune at
// 48 kHz.
//
// Signal flow: key -> nearest zone and root -> increment -> phase ramp
//   (reset at note on) -> interpolated soundfile read -> envelope -> pan
//   effect: stereo reverb (zita) mixed with the dry voices
// Techniques: soundfile with its length and rate outputs, linear
// interpolation between two reads, zone mapping by comparisons, a ramp
// reset by the gate, the freq/gain/gate convention, `effect`,
// re.zita_rev1_stereo.

declare name "Soundfile Sampler";
declare description "Polyphonic multisample sampler reading four zones from a sound file, with a shared reverb effect";
declare category "interfaces";
declare tags "soundfile, sampler, multisample, polyphony, effect, reverb, midi";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

// ---------------- the sound file: 1 part, 1 channel
sample = soundfile("Multisample [url:{'sounds/arpeggio.wav'}]", 1);
fileLength = (0, 0) : sample : _, !, !;      // frames of part 0
fileRate   = (0, 0) : sample : !, _, !;      // Hz
frame(i)   = (0, i) : sample : !, !, _;      // channel 0 at index i

// ---------------- the voice (process)
freq = hslider("freq [unit:Hz]", 440, 20, 20000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

tune    = hslider("h:[0]Sampler/[0]Tune [unit:cents]", 0, -100, 100, 1);
release = hslider("h:[0]Sampler/[1]Release [unit:s]", 0.3, 0.01, 3, 0.01);

voice = read * env <: *(1 - pan), *(pan)
with {
    key  = ba.hz2midikey(freq) + tune / 100;
    zone = (key >= 59) + (key >= 62.5) + (key >= 66.5);      // 0..3, nearest root
    root = (57, 61, 64, 69) : ba.selectn(4, zone);
    slot = int(fileLength / 4);                               // frames per zone
    inc  = 2 ^ ((key - root) / 12) * fileRate / ma.SR;        // frames per sample
    trig = gate > gate';
    pos  = (+(inc) : *(1 - trig)) ~ _;                        // restarts at note on
    p    = min(pos, slot - 2);                                // stay inside the zone
    i0   = int(p);
    fr   = p - i0;
    read = frame(zone * slot + i0) * (1 - fr) + frame(zone * slot + i0 + 1) * fr;
    env  = en.asr(0.001, 1, release, gate) * gain;
    pan  = 0.5 + (key - 63) / 40 : max(0.15) : min(0.85);
};

process = voice;

// ---------------- the shared effect: reverb mixed with the dry signal
revTime = hslider("h:[1]Reverb/[0]Time [unit:s]", 2.5, 0.5, 8, 0.1);
revMix  = hslider("h:[1]Reverb/[1]Mix", 0.25, 0, 1, 0.01) : si.smoo;

effect = _, _ <: *(1 - revMix), *(1 - revMix),
                 (re.zita_rev1_stereo(20, 200, 6000, revTime, revTime, 192000) : *(revMix), *(revMix))
       :> _, _;
