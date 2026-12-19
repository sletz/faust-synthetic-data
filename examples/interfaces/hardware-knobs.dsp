// Hardware control conventions for embedded boards (guitar pedal)
// A mono overdrive and tremolo pedal whose controls carry the metadata that
// embedded Faust architectures read to bind a UI element to a physical
// knob, switch or LED. The same label can hold the names used by several
// targets; each architecture keeps its own keys and ignores the others.
//   [knob:N]            a potentiometer: N = 1..6 on Hothouse
//                       (faust2hothouse), and on Daisy boards
//                       (faust2daisy), where a board description maps
//                       knob:N to an ADC pin. Used on hslider, vslider,
//                       nentry; the slider range is scaled to the pot,
//                       [scale:log] is honoured.
//   [toggle:N]          a 3-position toggle switch (Hothouse), on an nentry
//                       from 0 to 2, possibly with a [style:menu{...}].
//   [foot:N]            a footswitch (Hothouse), on a checkbox (latching)
//                       or a button (momentary).
//   [switch:N]          a push switch on Daisy boards (pod: switch:1, 2).
//   [OWL:A] ... [OWL:H] the parameters of OWL/Rebel Technology devices,
//                       [OWL:PUSH] and [OWL:BYPASS] their buttons (owl.cpp).
//   [BELA:ANALOG_0]...  an analog input of a Bela board, [BELA:DIGITAL_n]
//                       a digital pin (bela.cpp).
//   [adc:A0], [gpio:D8] direct pin names of the Daisy architecture, and on
//                       a bargraph [gpio:Dn] drives an output such as an LED
//                       ([mode:softpwm] dims it by software PWM).
// Knobs are noisy and quantized: every knob is smoothed with si.smoo.
//
// Signal flow: input -> drive (tanh) -> tone (tilt low-pass) -> tremolo
//              -> level, with a true bypass footswitch and an LED that
//              follows the tremolo
// Techniques: hardware metadata on every control, ma.tanh with a gain
// compensation, a crossfaded bypass (select2 would click), a toggle with a
// style:menu for the tremolo shape, a bargraph as an LED output.

declare name "Hardware Knobs";
declare description "Overdrive and tremolo pedal showing knob, switch, footswitch and LED metadata for embedded boards";
declare category "interfaces";
declare tags "hardware, embedded, knob, footswitch, daisy, owl, bela, pedal, metadata";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

drive  = hslider("[0]Drive [knob:1] [OWL:A] [BELA:ANALOG_0] [unit:dB]", 12, 0, 36, 0.1) : ba.db2linear : si.smoo;
tone   = hslider("[1]Tone [knob:2] [OWL:B] [BELA:ANALOG_1] [unit:Hz] [scale:log]", 3000, 500, 12000, 1) : si.smoo;
rate   = hslider("[2]Rate [knob:3] [OWL:C] [BELA:ANALOG_2] [unit:Hz] [scale:log]", 5, 0.5, 15, 0.01) : si.smoo;
depth  = hslider("[3]Depth [knob:4] [OWL:D] [BELA:ANALOG_3]", 0.5, 0, 1, 0.01) : si.smoo;
level  = hslider("[4]Level [knob:5] [OWL:E] [BELA:ANALOG_4] [unit:dB]", -6, -30, 6, 0.1) : ba.db2linear : si.smoo;
shape  = nentry("[5]Shape [toggle:1] [style:menu{'Sine':0;'Triangle':1;'Square':2}]", 0, 0, 2, 1);
bypass = checkbox("[6]Bypass [foot:1] [switch:1] [OWL:BYPASS] [BELA:DIGITAL_0]");

// tremolo LFO in [0, 1] with three shapes; the square is softened so it
// does not click
lfo = sine, tri, square : ba.selectn(3, shape)
with {
    p = os.lf_sawpos(rate);
    sine   = 0.5 + 0.5 * sin(2 * ma.PI * p);
    tri    = 1 - 2 * abs(p - 0.5);
    square = (p < 0.5) : si.smooth(ba.tau2pole(0.004));
};

// LED: brightness follows the tremolo, off when bypassed
led = lfo * (1 - bypass) : vbargraph("[7]LED [gpio:D8] [mode:softpwm] [style:led]", 0, 1);

overdrive = *(drive) : ma.tanh : /(ma.tanh(drive)) : fi.lowpass(1, tone);
tremolo   = *(1 - depth * attach(lfo, led));

pedal = overdrive : tremolo : *(level);

// crossfade between the effect and the dry signal in 10 ms
mix = bypass : si.smooth(ba.tau2pole(0.01));
process = _ <: (pedal : *(1 - mix)), *(mix) :> _;
