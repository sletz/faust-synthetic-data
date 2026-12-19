// Polyphonic synth for a Bela board with pots, a switch, a Trill Bar and a CV out
// A MIDI-played subtractive synthesizer and a shared stereo echo, written
// for faust2bela -nvoices 6 -effect auto. The controls are bound to the
// board by metadata that bela.cpp reads:
//   [BELA:ANALOG_n]      analog input n (0..7), a pot or a CV: the reading
//                        0..1 is scaled linearly to the slider's range, so
//                        log curves are computed in Faust (cutoff below);
//   [BELA:DIGITAL_n]     digital pin n: a button is 1 while the pin is high,
//                        a checkbox flips at each press (a push button that
//                        latches, as for the sub octave here);
//   [BELA:ANALOG_OUT_n]  analog output n, written from a bargraph: a CV out
//                        or an LED;
//   [TRILL:BAR_POS_0], [TRILL:BAR_LVL_0], [TRILL:BAR_TOUCH_0]
//                        position, pressure and touch of the first Trill Bar
//                        touch sensor; without BUFFERED a control returns
//                        to its default when the finger leaves the bar, like
//                        a ribbon that springs back. A touch is read on a
//                        button (bela.cpp binds Trill checkboxes only to
//                        the CRAFT sensor). The I2C address of the sensor
//                        is given by `declare trill_mappings`.
// The bar bends the pitch of all the voices (position, +-2 semitones around
// the middle), adds vibrato (pressure), and freezes the echo while it is
// touched. A desktop or web build shows the same controls as sliders.
//
// `effect`: the voices (process, 1 output each) are summed and sent to one
// instance of `effect` (1 -> 2): one echo for the whole instrument, whose
// tail is not cut when a voice is stolen.
//
// Signal flow: voice: saw (+ sub square) -> resonant low-pass -> ADSR
//   effect: dry + two echoes (left, right) with feedback, frozen by a
//   touch -> stereo out, and its level -> analog out 0
// Techniques: BELA and TRILL metadata, declare trill_mappings, exponential
// mapping of a linear pot, shared global controls in a polyphonic voice,
// the `effect` convention, an echo freeze (feedback 1, input muted),
// an envelope follower driving a bargraph output.

declare name "Bela Trill Synth";
declare description "Polyphonic synth with a shared echo for Bela: pots, switch, Trill Bar bend and vibrato, CV level out";
declare category "interfaces";
declare tags "bela, trill, hardware, embedded, polyphony, effect, echo, metadata";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:6]";
declare trill_mappings "{'BAR' : {'0' : 32}}";

import("stdfaust.lib");

// ---------------- board controls, shared by all the voices
cutoffPot = hslider("h:[0]Pots/[0]Cutoff [BELA:ANALOG_0]", 0.5, 0, 1, 0.001) : si.smoo;
resonance = hslider("h:[0]Pots/[1]Resonance [BELA:ANALOG_1]", 2, 0.7, 8, 0.01) : si.smoo : max(0.7);
release   = hslider("h:[0]Pots/[2]Release [unit:s] [BELA:ANALOG_2]", 0.4, 0.02, 3, 0.01);
sub       = checkbox("h:[1]Switches/[0]Sub octave [BELA:DIGITAL_0]");

bend    = hslider("h:[2]Trill/[0]Bend [TRILL:BAR_POS_0]", 0.5, 0, 1, 0.001) : si.smoo;
press   = hslider("h:[2]Trill/[1]Pressure [TRILL:BAR_LVL_0]", 0, 0, 1, 0.001) : si.smoo;
touched = button("h:[2]Trill/[2]Touch [TRILL:BAR_TOUCH_0]");

// ---------------- the voice (process): one copy per note
freq = hslider("freq [unit:Hz]", 440, 20, 20000, 0.01);
gain = hslider("gain", 0.5, 0, 1, 0.01);
gate = button("gate");

voice = osc : fi.resonlp(cutoff, resonance, 1) : *(env * 0.15)
with {
    vibrato = 2 ^ (press * 0.3 * os.osc(5.5) / 12);           // up to 0.3 semitone
    f = freq * 2 ^ ((bend - 0.5) * 4 / 12) * vibrato;         // +-2 semitones
    osc = os.sawtooth(f) + sub * 0.6 * os.square(f / 2);
    // linear pot -> 80 Hz .. 10 kHz, and a little key tracking
    cutoff = 80 * 2 ^ (cutoffPot * 7) * (1 + f / 2000) : min(16000);
    env = en.adsr(0.005, 0.2, 0.7, release, gate) * gain;
};

process = voice;

// ---------------- the shared effect: stereo echo with freeze, level out
echoTime = hslider("h:[3]Echo/[0]Time [unit:ms]", 375, 50, 1000, 1) : si.smoo;
echoFb   = hslider("h:[3]Echo/[1]Feedback", 0.45, 0, 0.9, 0.01);
echoMix  = hslider("h:[3]Echo/[2]Mix", 0.3, 0, 1, 0.01) : si.smoo;

frozen = touched : si.smoo;                                   // no click
fb     = echoFb + (0.995 - echoFb) * frozen;                 // hold the repeats
line(t) = (+ : de.fdelay(131072, t * ma.SR / 1000)) ~ *(fb);
echo = *(1 - frozen) <: line(echoTime), line(echoTime * 4 / 3);

levelOut(x) = attach(x, an.amp_follower(0.1, x) : vbargraph("h:[3]Echo/[3]Level [BELA:ANALOG_OUT_0]", 0, 1));

effect = _ <: _, _, (echo : *(echoMix), *(echoMix)) :> levelOut, _;
