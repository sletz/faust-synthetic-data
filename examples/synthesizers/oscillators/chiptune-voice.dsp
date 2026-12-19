// Chip-tune voice
// A voice in the style of the sound chips of 8-bit game consoles: a pulse
// wave with three duty cycles (12.5 %, 25 %, 50 %), a triangle quantized to
// 16 levels (4 bits) and 32 steps per period, and a noise channel made by a
// 15-bit linear feedback shift register (LFSR) clocked at a rate that follows
// the note, with a "short" mode that loops after a few dozen steps and sounds
// metallic. The volume envelope is quantized to 16 steps too. Nothing is
// band-limited on purpose: the aliasing is part of the sound.
//
// Signal flow: freq -> phasor -> (pulse | 4-bit triangle | LFSR noise)
//              -> wave selector -> 16-step volume envelope -> gain
// Techniques: phasor written with ~; the triangle as an integer staircase;
// the LFSR from integer bit operations (&, |, xor, >>, <<) in a recursion,
// started by the impulse 1-1' so that its state is never zero, and held by
// select2 between clock ticks; quantized envelope with floor; [nvoices:4]
// like the few channels of a sound chip.

declare name "Chip-Tune Voice";
declare description "8-bit console style voice: pulse with duty cycles, 4-bit triangle, LFSR noise and stepped envelope";
declare category "synthesizers/oscillators";
declare tags "chiptune, 8-bit, pulse, lfsr, noise, triangle, retro, instrument";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:4]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 440, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

wave      = nentry("[0]Wave [style:menu{'Pulse 12.5%':0;'Pulse 25%':1;'Pulse 50%':2;'Triangle':3;'Noise':4}]", 1, 0, 4, 1);
shortMode = checkbox("[1]Short Noise");
decay     = hslider("[2]Decay [unit:s]", 0.6, 0.02, 4, 0.01);
sustain   = hslider("[3]Sustain", 0.5, 0, 1, 0.01);

// phase in [0, 1) at the note frequency
phasor(f) = (+(f / ma.SR) : ma.frac) ~ _;
phase = phasor(freq);

pulse(duty) = ba.if(phase < duty, 1, -1);

// 32 steps per period, levels 15 14 .. 0 0 .. 15, scaled to -1 .. +1
triangle4bit = level / 7.5 - 1
with {
    step  = int(phase * 32);
    level = ba.if(step < 16, 15 - step, step - 16);
};

// 15-bit LFSR noise, one shift per clock tick
lfsrNoise = (shiftRegister : &(1)) * 2 - 1
with {
    clock = phasor(min(freq * 8, ma.SR / 2));
    tick  = clock < clock';
    tap   = select2(shortMode, 1, 6);       // second feedback bit
    shift(s) = (s >> 1) | (((s & 1) xor ((s >> tap) & 1)) << 14);
    shiftRegister = loop ~ _
    with {
        loop(prev) = select2(tick, s, shift(s))
        with { s = prev | (1 - 1'); };       // seed: never the zero state
    };
};

osc = ba.selectn(5, int(wave),
                 pulse(0.125), pulse(0.25), pulse(0.5), triangle4bit, lfsrNoise);

// envelope quantized to 16 volume steps
env = en.adsr(0.002, decay, sustain, 0.05, gate) : quantize
with { quantize(x) = floor(x * 15 + 0.5) / 15; };

process = osc * env * gain * 0.2;
