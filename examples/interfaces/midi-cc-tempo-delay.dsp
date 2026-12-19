// MIDI-mapped tempo delay (CC, clock, start/stop)
// A stereo filtered delay whose every control is reachable from a MIDI
// controller, and whose delay time follows the tempo of a MIDI clock when
// one is received. The metadata used:
//   [midi:ctrl N]    a control change; the 0..127 value is mapped to the
//                    range of the slider. The numbers follow common use:
//                    CC 74 brightness (cutoff), CC 71 resonance, CC 12 and
//                    13 effect controls, CC 94 the depth of a delay effect;
//   [midi:chanpress] channel aftertouch, here a temporary feedback boost;
//   [midi:clock]     a checkbox that changes state at each clock message
//                    (24 per quarter note), so each change is a tick;
//   [midi:start] [midi:stop]  a checkbox set to 1 by Start and to 0 by Stop.
// The tempo is measured from the clock: the number of samples between two
// ticks, times 24, is the length of a quarter note. If no tick arrives for
// half a second, or the transport is stopped, the delay falls back to the
// Tempo slider. The `[midi:on]` option turns MIDI on in the architectures.
//
// Signal flow: L, R -> (+ feedback) -> delay (beat division of the tempo)
//              -> band-pass tone -> feedback; output = dry + wet
// Techniques: MIDI metadata, tick detection (x != x'), a sample counter
// latched at each tick, select2 to fall back to the slider, de.fdelay with
// a smoothed time, fi.resonbp and fi.highpass in the loop.

declare name "MIDI CC Tempo Delay";
declare description "Stereo filtered delay mapped to MIDI CCs, aftertouch and synced to MIDI clock";
declare category "interfaces";
declare tags "midi, cc, midi clock, tempo, delay, aftertouch, sync";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on]";

import("stdfaust.lib");

tempoUI  = hslider("[0]Tempo [unit:BPM]", 120, 40, 240, 0.1);
division = nentry("[1]Division [midi:ctrl 12] [style:menu{'1/4':0;'1/8 dotted':1;'1/8':2;'1/8 triplet':3;'1/16':4}]", 1, 0, 4, 1);
feedback = hslider("[2]Feedback [midi:ctrl 13]", 0.45, 0, 0.9, 0.01) : si.smoo;
tone     = hslider("[3]Tone [midi:ctrl 74] [unit:Hz] [scale:log]", 1800, 300, 8000, 1) : si.smoo;
reso     = hslider("[4]Resonance [midi:ctrl 71]", 0.8, 0.5, 4, 0.01) : si.smoo;
mix      = hslider("[5]Mix [midi:ctrl 94]", 0.35, 0, 1, 0.01) : si.smoo;
pressure = hslider("[6]Pressure [midi:chanpress]", 0, 0, 1, 0.01) : si.smoo;
clock    = checkbox("[7]Clock [midi:clock] [hidden:1]");
running  = checkbox("[8]Running [midi:start] [midi:stop] [hidden:1]");

// --- tempo from the MIDI clock
tick = clock != clock';                               // one sample per message
sinceTick = (+(1) : *(1 - tick)) ~ _;                 // samples since the last tick
interval = sinceTick' + 1 : ba.latch(tick);           // samples between two ticks
clockBpm = 60 * ma.SR / (24 * max(1, interval));
clockAlive = (sinceTick < 0.5 * ma.SR) & running & (interval > 0);
bpm = select2(clockAlive, tempoUI, clockBpm : max(20) : min(300))
    : hbargraph("[9]Current tempo [unit:BPM]", 20, 300);

// --- delay time in seconds from the beat division
beats = (1, 0.75, 0.5, 1/3, 0.25) : ba.selectn(5, division);
delayTime = 60 / bpm * beats : si.smooth(ba.tau2pole(0.1));

maxDelay = 2 ^ 18;   // samples: 2 s at 96 kHz, a quarter note at 30 BPM

// feedback boosted by aftertouch, kept below 0.95
fb = min(0.95, feedback + pressure * 0.3);

loop = (+ : de.fdelay(maxDelay, delayTime * ma.SR) : voicing) ~ *(fb)
with {
    voicing = fi.highpass(1, 120) : fi.resonbp(tone, reso, 1) : ma.tanh;
};

channel = _ <: _, loop : *(1 - mix * 0.5), *(mix) :> _;

process = channel, channel;
