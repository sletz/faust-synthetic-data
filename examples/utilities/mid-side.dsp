// Mid/side encoder, processor and decoder
// Converts a left/right pair into mid (what both channels share, M) and
// side (what differs, S), and back. In "Process" mode the signal is
// encoded, the mid and side levels are adjusted (stereo width, mid or side
// solo, a high-pass on the side to keep the bass mono, as in mastering) and
// decoded to left/right. "Encode" outputs M and S themselves, for a
// mid/side recording or another M/S process, and "Decode" turns an M/S pair
// (such as an M/S microphone recording) into left/right. Two inputs, two
// outputs.
//
// Signal flow: L, R -> M = (L + R)/sqrt 2, S = (L - R)/sqrt 2
//              -> mid gain, side gain x width, side high-pass
//              -> L = (M + S)/sqrt 2, R = (M - S)/sqrt 2
// Techniques: the orthonormal sum/difference matrix (encode followed by
// decode gives back the input exactly), the same matrix used for both
// directions, fi.highpass on the side only, ba.selectn over the three
// modes, si.smoo on the gains.

declare name "Mid/Side";
declare description "Mid/side encoder, decoder and processor with width, mid/side gains, solos and side high-pass";
declare category "utilities";
declare tags "mid side, stereo width, encoder, decoder, mastering, m/s";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

mode    = nentry("[0]Mode [style:menu{'Process':0;'Encode':1;'Decode':2}]", 0, 0, 2, 1);
width   = hslider("[1]Width [unit:%]", 100, 0, 200, 1) / 100 : si.smoo;
midDb   = hslider("[2]Mid gain [unit:dB]", 0, -24, 12, 0.1) : ba.db2linear : si.smoo;
sideDb  = hslider("[3]Side gain [unit:dB]", 0, -24, 12, 0.1) : ba.db2linear : si.smoo;
sideHp  = hslider("[4]Side high-pass [unit:Hz] [scale:log]", 20, 20, 500, 1);
listen  = nentry("[5]Listen [style:menu{'Stereo':0;'Mid only':1;'Side only':2}]", 0, 0, 2, 1);

// sum and difference scaled by 1/sqrt(2): its own inverse
msMatrix(a, b) = (a + b) / sqrt(2), (a - b) / sqrt(2);

// mid and side gains of the three listen choices
listenMid  = (1, 1, 0) : ba.selectn(3, listen) : si.smoo;
listenSide = (1, 0, 1) : ba.selectn(3, listen) : si.smoo;

processMS(m, s) = m * midDb * listenMid,
                  (s : fi.highpass(2, sideHp)) * sideDb * width * listenSide;

processed = msMatrix : processMS : msMatrix;
encoded   = msMatrix;
decoded   = msMatrix;

// the three modes, pairs interleaved so that selectn picks one pair
process = _, _ <: processed, encoded, decoded
        : ro.interleave(2, 3)
        : ba.selectn(3, mode), ba.selectn(3, mode);
