// Octave-band spectrum analyzer
// A real-time spectrum display with the ten ISO octave bands from 31.5 Hz
// to 16 kHz, as on the front panel of a graphic equalizer or an RTA. The
// input is split by a bank of Butterworth band-split filters; the RMS level
// of each band is averaged over a chosen time and shown in dB on a vertical
// bargraph. A sine at full scale reads about -3 dB in its band. The audio
// passes through unchanged (1 -> 1).
//
// Signal flow: input -> octave analyzer (10 bands, band 0 the highest)
//              -> RMS per band -> dB -> vbargraph per band
// Techniques: an.mth_octave_analyzer5 (5th-order Butterworth splits, one
// band per octave, top crossover at 16 kHz / sqrt(2) so that the band
// centres fall on the ISO frequencies), an.rms_envelope_tau for the band
// levels, labels chosen per band by pattern matching, par over the bands,
// attach to show the meters without changing the audio.

declare name "Octave Spectrum Analyzer";
declare description "Ten-band ISO octave real-time analyzer with RMS bargraphs, audio pass-through";
declare category "analysis";
declare tags "spectrum analyzer, rta, octave bands, filter bank, bargraph, rms";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

nBands = 10;
fTop = 16000 / sqrt(2); // crossover between the 8 kHz and 16 kHz bands

averaging = hslider("[0]Averaging [unit:ms]", 200, 10, 2000, 1) / 1000;
offset    = hslider("[1]Offset [unit:dB]", 0, -20, 20, 0.1);

// one vertical bargraph per band, highest band first as the bank outputs
// them, ordered low to high on screen by their [n] index
band(0, x) = x : vbargraph("[9]16k [unit:dB]", -70, 6);
band(1, x) = x : vbargraph("[8]8k [unit:dB]", -70, 6);
band(2, x) = x : vbargraph("[7]4k [unit:dB]", -70, 6);
band(3, x) = x : vbargraph("[6]2k [unit:dB]", -70, 6);
band(4, x) = x : vbargraph("[5]1k [unit:dB]", -70, 6);
band(5, x) = x : vbargraph("[4]500 [unit:dB]", -70, 6);
band(6, x) = x : vbargraph("[3]250 [unit:dB]", -70, 6);
band(7, x) = x : vbargraph("[2]125 [unit:dB]", -70, 6);
band(8, x) = x : vbargraph("[1]63 [unit:dB]", -70, 6);
band(9, x) = x : vbargraph("[0]31.5 [unit:dB]", -70, 6);

level = an.rms_envelope_tau(averaging) : max(1e-10) : ba.linear2db : +(offset) : max(-70);

analyzer = an.mth_octave_analyzer5(1, fTop, nBands)
         : hgroup("[2]Spectrum", par(i, nBands, level : band(i)))
         :> _; // one signal for attach (its value is not used)

process = _ <: attach(_, analyzer);
