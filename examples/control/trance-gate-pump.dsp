// Trance gate and pump
// A stereo rhythmic gain modulator built from the library's simple
// low-frequency shapes, locked to a tempo. Three gain shapes:
//   chop      os.lf_squarewavepos: on for the first half of each step, off
//             for the second, the "trance gate" chop
//   pump      os.lf_saw rescaled to [0, 1]: the gain drops at each step and
//             rises again, like a compressor keyed by a kick (sidechain pump)
//   swell     the same ramp turned over with ma.neg: loud at the step, then
//             fading out, a reversed pump
// The edges of the chop are softened by a one-pole smoother whose time is
// set in milliseconds, so the gate does not click. A second square wave at
// half the step rate, os.lf_squarewave (-1 or +1), throws the sound left and
// right on alternate steps (ping-pong).
//
// Signal flow: tempo, division -> step rate
//              -> chop / pump / swell shape -> edge smoothing -> depth
//              -> gain on both channels, with an alternating pan
// Techniques: os.lf_squarewavepos, os.lf_squarewave and os.lf_saw as tempo-
// locked LFOs (they all start a cycle together at time 0), ma.neg to reverse
// a ramp, ba.selectn for the shape, si.smooth with ba.tau2pole for the edges,
// a constant-power balance with sin and cos.

declare name "Trance Gate and Pump";
declare description "Tempo-locked stereo chop, sidechain-style pump and swell gain shapes with ping-pong panning";
declare category "control";
declare tags "trance gate, lfo, tempo sync, sidechain, pump, square wave, sawtooth, ping-pong";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

tempo  = hslider("[0]Tempo [unit:BPM]", 128, 40, 240, 0.1);
div    = nentry("[1]Step [style:menu{'1/4':0;'1/8':1;'1/16':2;'1/32':3}]", 2, 0, 3, 1);
shape  = nentry("[2]Shape [style:menu{'chop':0;'pump':1;'swell':2}]", 0, 0, 2, 1);
depth  = hslider("[3]Depth", 0.9, 0, 1, 0.01) : si.smoo;
edge   = hslider("[4]Edge [unit:ms]", 4, 0.5, 50, 0.1);
pingPong = hslider("[5]Ping-Pong", 0.5, 0, 1, 0.01) : si.smoo;

// steps per second: a quarter note is one beat, each menu entry halves it
rate = tempo / 60 * (2 ^ div);

// the three gain shapes, all in [0, 1]
chop  = os.lf_squarewavepos(rate);            // 1 then 0 within each step
ramp  = os.lf_saw(rate);                      // -1 -> +1 within each step
pump  = 0.5 + 0.5 * ramp;                     // rises after each step start
swell = 0.5 + 0.5 * ma.neg(ramp);             // falls after each step start

shaped = (chop, pump, swell) : ba.selectn(3, shape)
       : si.smooth(ba.tau2pole(edge * 0.001));

gainMod = 1 - depth * (1 - shaped);

// alternate steps go left and right: a square wave at half the step rate
side = os.lf_squarewave(rate / 2) * pingPong : si.smooth(ba.tau2pole(edge * 0.001));
angle = (side + 1) * ma.PI / 4;               // 0 = left, pi/4 = centre, pi/2 = right
panL = cos(angle) * sqrt(2);
panR = sin(angle) * sqrt(2);

process = _, _ : *(gainMod * panL), *(gainMod * panR) : *(0.7), *(0.7);
