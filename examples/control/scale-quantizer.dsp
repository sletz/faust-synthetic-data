// Scale quantizer
// Two slow oscillators and a clock play in tune. Their sum draws a contour that
// goes through every pitch; the clock samples it, and the quantizer moves each
// sample to the note of the chosen scale just below. This is the oldest patch of
// modular synthesizers: LFO, sample and hold, quantizer, oscillator. Snap goes
// from the raw contour, out of tune, to the exact notes.
//
// A second voice follows the same contour lower down, through a quantizer of its
// own. Both land on the scale, so the interval between them changes from note to
// note, now a major third, now a minor one, and still belongs to the key: a
// harmonizer would keep it the same.
//
// The frequencies are lists of ratios to the root: equal temperament for the
// modes, just intonation for Natural, and a Japanese scale for Kumoi.
//
// Signal flow: two LFOs -> contour in octaves -> sample and hold -> quantizer
//              -> triangle and pulse voices with a pluck envelope -> stereo
// Techniques: qu.quantize and the scales of quantizers.lib, ba.latch on ba.beat,
// ba.selectn over a list of scales, interpolation in octaves between the raw
// and the exact pitch, one function for two voices.

declare name "Scale Quantizer";
declare description "Self-playing LFO and sample-and-hold melody in two voices, quantized to a choice of scales";
declare category "control";
declare tags "quantizer, scale, sample and hold, lfo, melody, modular, harmony, tuning";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

scale = nentry("h:[0]Scale/[0]Scale [style:menu{'Major':0;'Dorian':1;'Phrygian':2;'Lydian':3;'Minor':4;'Pentatonic':5;'Kumoi':6;'Natural':7;'Chromatic':8}]", 5, 0, 8, 1);
root  = hslider("h:[0]Scale/[1]Root [unit:midi]", 45, 36, 60, 1) : ba.midikey2hz;
snap  = hslider("h:[0]Scale/[2]Snap [tooltip:0 for the raw contour, 1 for the notes of the scale]", 1, 0, 1, 0.01);

tempo = hslider("h:[1]Contour/[0]Tempo [unit:BPM] [tooltip:notes per minute]", 300, 60, 720, 1);
range = hslider("h:[1]Contour/[1]Range [unit:oct]", 2, 0.2, 3, 0.01);
wave  = hslider("h:[1]Contour/[2]Wave [unit:Hz] [scale:log]", 0.31, 0.02, 3, 0.01);

below  = hslider("h:[2]Voices/[0]Second Voice [unit:st] [tooltip:how far below the first, before the quantizer]", 4, 1, 12, 1);
second = hslider("h:[2]Voices/[1]Second Level", 0.6, 0, 1, 0.01) : si.smoo;
pluck  = hslider("h:[2]Voices/[2]Decay [unit:s]", 0.35, 0.05, 2, 0.01);
level  = hslider("h:[2]Voices/[3]Level", 0.5, 0, 1, 0.01) : si.smoo;

tick = ba.beat(tempo);

// octaves above the root: a fast wave on a slow one, whose ratio never repeats
contour = range * (0.7 * os.lf_trianglepos(wave) + 0.3 * os.lf_trianglepos(wave / ma.PI)) + 1 : ba.latch(tick);

quantize(f) = par(i, 9, tune(i)) : ba.selectn(9, scale)
with {
    // qu.quantize goes down to the next note: a hair more keeps the exact ones
    tune(i) = qu.quantize(root, notes(i), f * 1.0001);
    notes(0) = qu.ionian;   notes(1) = qu.dorian;  notes(2) = qu.phrygian;
    notes(3) = qu.lydian;   notes(4) = qu.eolian;  notes(5) = qu.pentanat;
    notes(6) = qu.kumoi;    notes(7) = qu.natural; notes(8) = qu.dodeca;
};

// the pitch between the raw one and the exact one, in octaves
pitch(oct) = raw * (quantize(raw) / raw) ^ snap
with { raw = root * 2 ^ oct; };

envelope = tick : en.ar(0.003, pluck);

voice(wave, oct) = pitch(oct) : wave : fi.lowpass(2, 400 + 3000 * envelope) : *(envelope);

pulse(f) = os.pulsetrain(f, 0.3);

high = voice(os.triangle, contour);
low  = voice(pulse, contour - below / 12) * second * 0.5;

process = high * level, low * level <: *(0.7) + *(0.4), *(0.4) + *(0.7);
