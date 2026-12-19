// Motion sensor instrument for smartphones
// A drone and a shaker played by moving a phone, in the manner of the
// SmartFaust pieces and of the apps made with faust2android, faust2ios,
// faust2smartkeyb or the Web export. The accelerometer and gyroscope are
// mapped to controls by metadata in their labels:
//   [acc: a c min mid max]   accelerometer, m/s^2 (gravity is 9.81)
//   [gyr: a c min mid max]   gyroscope, rad/s
// a: axis (0 = x, across the screen, 1 = y, along it, 2 = z, through it)
// c: curve (0 up: min -> slider min, mid -> default, max -> slider max;
//           1 down: the same reversed; 2 up-down: min and max give the
//           slider min, mid its max; 3 down-up: the reverse of 2)
// The architecture interpolates linearly between the three points, so the
// slider's default value is what the sensor gives at `mid`.
//   - tilting the phone left/right (x axis) sets the pitch;
//   - tilting it forwards/backwards (y axis) opens the filter;
//   - lying flat, screen up (z axis = 9.81) gives the loudest drone, and the
//     drone fades when the phone stands upright (curve 0 on z);
//   - turning it around its vertical axis (gyroscope z) adds vibrato;
//   - shaking it triggers the shaker: three hidden controls receive the raw
//     acceleration, whose high-passed magnitude is compared to a threshold.
// [hidden:1] keeps the raw sensor controls out of the interface. On a
// desktop, the sliders can be moved by hand and the result is the same.
//
// Signal flow: sensors -> controls -> (drone: saws -> resonant low-pass;
//              shaker: |high-passed acceleration| -> trigger -> noise burst)
// Techniques: [acc:] and [gyr:] metadata with the four curves, [hidden:1],
// si.smoo on every sensor control (sensors arrive at a low rate and are
// noisy), a trigger with hysteresis from the acceleration magnitude.

declare name "Mobile Sensors";
declare description "Smartphone instrument mapping accelerometer and gyroscope to a drone and a shake-triggered shaker";
declare category "interfaces";
declare tags "accelerometer, gyroscope, sensors, smartphone, mobile, smartfaust, metadata";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// tilt left/right: -10 m/s^2 -> MIDI 45, flat -> 57, +10 -> 69
pitch  = hslider("[0]Pitch [acc: 0 0 -10 0 10] [unit:MIDI]", 57, 45, 69, 0.01) : si.smoo;
// tilt forwards/backwards, reversed: tilting towards you opens the filter
bright = hslider("[1]Brightness [acc: 1 1 -10 0 10]", 0.5, 0, 1, 0.01) : si.smoo;
// screen up (z = 9.81) -> loud, upright (z = 0) -> quiet
volume = hslider("[2]Volume [acc: 2 0 -10 9.81 10]", 0.7, 0, 0.75, 0.01) : si.smoo;
// spinning the phone in either direction (curve 3, down-up) adds vibrato
vib    = hslider("[3]Vibrato [gyr: 2 3 -6 0 6]", 0, 0, 1, 0.01) : si.smoo;

threshold = hslider("[5]Shake threshold [unit:m/s^2]", 8, 2, 20, 0.1);

// raw acceleration of axis i for the shake detector, hidden from the
// interface (%i is replaced by the axis number in the label)
raw(i) = hslider("h:[4]Raw/Acc %i [acc: %i 0 -20 0 20] [hidden:1]", 0, -20, 20, 0.01);

// --- drone: a root and a fifth, a resonant low-pass opened by the tilt
drone = (os.sawtooth(f) + os.sawtooth(f * 1.4983) * 0.6 + os.sawtooth(f / 2) * 0.5)
      : fi.resonlp(cutoff, 2, 0.25) : *(volume)
with {
    f = ba.midikey2hz(pitch + vib * 0.4 * os.osc(5.5));
    cutoff = 150 * 2 ^ (bright * 5) : si.smoo;
};

// --- shaker: the changing part of the acceleration (gravity removed by a
// high-pass), its magnitude, and a trigger with hysteresis
shakeAmount = sqrt(par(i, 3, raw(i) : si.smoo : fi.highpass(1, 2) : (_ <: *)) :> _);
shaking = ((shakeAmount > threshold) | ((shakeAmount > threshold * 0.5) & _)) ~ _;
trigger = shaking > shaking';
strength = shakeAmount / 20 : min(1) : ba.latch(trigger);

shaker = no.noise : fi.bandpass(1, 3000, 9000) : *(en.ar(0.002, 0.12, trigger) * strength * 0.6);

process = drone + shaker;
