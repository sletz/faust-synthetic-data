// Sonification mapper
// Parameter-mapping sonification: three data values, normalized to 0..1 and
// sent by a host as controls (a sensor, a weather feed, a plant, a stock
// series), become three audible dimensions. Data 1 sets the pitch, over a
// chosen range and optionally snapped to a pentatonic scale, and the stereo
// position (low values left, high values right). Data 2 sets the timbre
// (the FM index, from a pure tone to a bright metallic one). Data 3 sets the
// activity: how many notes per second and how loud. Each value is smoothed
// first so that noisy data do not click, and bargraphs show the mapped
// values in physical units.
//
// Signal flow: data 1/2/3 -> smoothing -> mapping (pitch, index, rate)
//              rate -> note clock -> envelope; pitch, index -> FM tone
//              -> * envelope -> pan (data 1) -> stereo
// Techniques: si.smooth with ba.tau2pole for the data lag, exponential
// mapping of a 0..1 value to Hz and notes per second, optional scale
// quantization with ba.selectn, a variable-rate clock written with ~,
// os.osc phase-modulation FM, en.ar, sp.panner, hbargraph for the mapped
// values.

declare name "Sonification Mapper";
declare description "Parameter-mapping sonification: three data streams mapped to pitch and pan, timbre, and note rate";
declare category "generative";
declare tags "sonification, mapping, data, auditory display, fm, generative";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

lag = hslider("v:Mapping/[0]Data Smoothing [unit:s]", 0.3, 0.01, 5, 0.01);
d1 = hslider("v:Data/[0]Data 1 Pitch", 0.4, 0, 1, 0.001) : si.smooth(ba.tau2pole(lag));
d2 = hslider("v:Data/[1]Data 2 Timbre", 0.3, 0, 1, 0.001) : si.smooth(ba.tau2pole(lag));
d3 = hslider("v:Data/[2]Data 3 Activity", 0.5, 0, 1, 0.001) : si.smooth(ba.tau2pole(lag));
lowNote  = hslider("v:Mapping/[1]Lowest Note [unit:midi]", 48, 24, 84, 1);
range    = hslider("v:Mapping/[2]Pitch Range [unit:st]", 24, 6, 48, 1);
quantize = checkbox("v:Mapping/[3]Snap to Scale");
level    = hslider("v:Mapping/[4]Level", 0.6, 0, 1, 0.01) : si.smoo;

//----------------------------- mappings ------------------------------------
// data 1 -> MIDI note, continuous or snapped to a major pentatonic scale
snap(n) = octave * 12 + ((0, 2, 4, 7, 9) : ba.selectn(5, degree))
with {
    rel = n - lowNote;
    steps = int(rel / 12 * 5 + 0.5);   // 5 degrees per octave, rounded
    octave = int(steps / 5);
    degree = steps % 5;
};
note = select2(quantize, raw, lowNote + snap(raw)) with { raw = lowNote + d1 * range; };
freq = ba.midikey2hz(note) : hbargraph("v:Mapped/Pitch [unit:Hz]", 20, 20000);

// data 2 -> modulation index, data 3 -> notes per second (exponential)
index = d2 * 6 : hbargraph("v:Mapped/FM Index", 0, 6);
rate = 0.5 * pow(24, d3) : hbargraph("v:Mapped/Notes per Second", 0.5, 12);
loudness = 0.4 + 0.6 * d3;

//----------------------------- sound ---------------------------------------
phase = (+(rate / ma.SR) : ma.frac) ~ _;
tick = (phase < phase') | (1 - 1');
env = en.ar(0.003, min(0.8, 1.5 / rate), tick);

// phase-modulation FM: carrier : modulator ratio 1 : 2
tone = sin(2 * ma.PI * os.lf_sawpos(freq) + index * env * os.osc(2 * freq));

process = tone * env * loudness * level : sp.panner(d1);
