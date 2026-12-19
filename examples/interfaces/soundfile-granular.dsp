// Granular cloud from a sound file
// Eight streams of short grains read the sound file sounds/arpeggio.wav
// (made by sounds/make-sounds.py) and scatter them in time, pitch and
// space. Each stream runs a phase from 0 to 1 over one grain; at each
// restart it draws a new start position near the reading position, a new
// pitch deviation and a new place in the stereo field, and the grain is
// shaped by a Hann window (sin^2). The streams are offset by 1/8 of a
// grain, so the cloud is dense and even; Spread and Jitter turn it from a
// frozen, time-stretched sound into a shimmering texture. Scan moves the
// reading position through the file (1 = the speed of the recording,
// 0 = frozen at Position).
//
// The soundfile primitive has two inputs (part number, read index in
// frames) and 2 + n outputs (length in frames, sample rate, n channels).
// The program reads the length and the rate of the file instead of
// assuming them, so grain sizes and pitches stay right whatever file is
// loaded, at any host rate. Fractional read positions are interpolated
// linearly between two frames. The relative path is resolved by the
// architecture (the working directory or a sound directory for SoundUI, the
// .dsp folder for the scripts that embed sound files with -soundfile).
//
// Signal flow: shared grain phase -> 8 offset phases -> at each restart:
//   latch random start, pitch, pan -> interpolated soundfile read x Hann
//   window -> pan -> stereo sum
// Techniques: soundfile with its length and rate outputs, per-stream
// random values from no.noises latched on the restart (ba.latch), wrapped
// phases written with ~, par over the streams, linear interpolation.

declare name "Soundfile Granular";
declare description "Eight-stream granular cloud reading a sound file, with position, scan, spread, pitch jitter and stereo scatter";
declare category "interfaces";
declare tags "soundfile, granular, grains, texture, time stretch, sampler";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

G = 8;   // grain streams

// ---------------- the sound file: 1 part, 1 channel
sample     = soundfile("Source [url:{'sounds/arpeggio.wav'}]", 1);
fileLength = (0, 0) : sample : _, !, !;
fileRate   = (0, 0) : sample : !, _, !;
frame(i)   = (0, i) : sample : !, !, _;
// linear interpolation between frames, wrapped inside the file
readAt(p) = frame(i0) * (1 - fr) + frame((i0 + 1) % len) * fr
with {
    len = max(1, fileLength);
    q  = p - floor(p / len) * len;
    i0 = int(q);
    fr = q - i0;
};

// ---------------- controls
position = hslider("h:[0]Reading/[0]Position", 0.3, 0, 1, 0.001);
scan     = hslider("h:[0]Reading/[1]Scan [unit:x]", 0.1, -1, 1, 0.01);
spread   = hslider("h:[0]Reading/[2]Spread", 0.05, 0, 1, 0.001);
size     = hslider("h:[1]Grains/[0]Size [unit:ms]", 120, 20, 500, 1) / 1000;
pitch    = hslider("h:[1]Grains/[1]Pitch [unit:semitones]", 0, -12, 12, 0.01);
jitter   = hslider("h:[1]Grains/[2]Jitter [unit:semitones]", 0.1, 0, 7, 0.01);
width    = hslider("h:[1]Grains/[3]Stereo width", 0.8, 0, 1, 0.01);
volume   = hslider("[2]Volume [unit:dB]", 0, -40, 6, 0.1) : ba.db2linear : si.smoo;

wrap(x) = x - floor(x);
phasor(inc) = (+(inc) : wrap) ~ _;

grainPhase = phasor(1 / (size * ma.SR));                       // one grain
scanPhase  = phasor(scan * fileRate / (max(1, fileLength) * ma.SR));
center     = wrap(position + scanPhase);                        // 0..1 of the file

// ---------------- one grain stream
stream(k) = readAt(pos) * window <: *(1 - pan), *(pan)
with {
    ph      = wrap(grainPhase + k / G);
    restart = (ph < ph') | (1 - 1');
    rnd(j)  = no.noises(3 * G, 3 * k + j) : ba.latch(restart); // -1..1, held
    start   = wrap(center + spread * 0.5 * rnd(0)) * fileLength;
    ratio   = 2 ^ ((pitch + jitter * rnd(1)) / 12);
    pos     = start + ph * size * fileRate * ratio;             // file frames
    window  = sin(ma.PI * ph) ^ 2;
    pan     = 0.5 + 0.5 * width * rnd(2);
};

process = par(k, G, stream(k)) :> par(i, 2, *(volume * 2 / sqrt(G)));
