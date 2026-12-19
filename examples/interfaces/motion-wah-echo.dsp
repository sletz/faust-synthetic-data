// Motion-controlled wah and echo for a phone or tablet
// A stereo effect for a guitar or a voice plugged into a mobile device
// (faust2android, faust2ios, faust2smartkeyb, the Web export with motion
// permission): the device is the pedal. Each control receives a sensor
// through metadata in its label,
//   [acc: axis curve min mid max]   accelerometer (m/s^2, gravity = 9.81)
//   [gyr: axis curve min mid max]   gyroscope (rad/s)
// axis 0 = x (across the screen), 1 = y (along it), 2 = z (through it);
// the sensor values min, mid and max are sent, with curve 0, to the
// slider's minimum, its default and its maximum, linearly in between.
// The mappings used here:
//   - Wah: tilting the device forwards and backwards (y) rocks the pedal,
//     [acc: 1 0 -8 0 8]: flat gives the default (half-open);
//   - Echo send: a one-sided mapping, [acc: 0 0 0 0 10]: nothing while
//     the device leans right or lies flat, more as it leans left (sensor
//     values below `min` stay at the slider minimum);
//   - Echo feedback: spinning the device on the table (gyroscope z) in
//     either direction raises it, curve 3 (down-up: mid -> slider minimum,
//     min and max -> slider maximum), and it falls back when the spin stops;
//   - Mute by turning the screen down: [acc: 2 0 -9.81 0 9.81] with the
//     default at the slider maximum, so flat or upright is full level and
//     only face down (z = -9.81) silences the output.
// Sensors are noisy and arrive at a low rate: every sensor control is
// smoothed with si.smoo. On a desktop the same controls are plain sliders.
//
// Signal flow: L, R -> wah (ve.crybaby) -> dry + echo send -> ping-pong
//              echo with feedback -> mute -> L, R
// Techniques: [acc:] and [gyr:] metadata with curves 0 and 3, a one-sided
// mapping, a default at the slider maximum, si.smoo on every sensor
// control, ve.crybaby, a cross-fed echo written with ~ and ro.cross.

declare name "Motion Wah Echo";
declare description "Stereo wah and ping-pong echo played by tilting, leaning, spinning and turning over a phone";
declare category "interfaces";
declare tags "accelerometer, gyroscope, sensors, mobile, wah, echo, metadata";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

// ---------------- sensor-driven controls
wah      = hslider("[0]Wah [acc: 1 0 -8 0 8]", 0.5, 0, 1, 0.01) : si.smoo;
send     = hslider("[1]Echo send [acc: 0 0 0 0 10]", 0, 0, 1, 0.01) : si.smoo;
feedback = hslider("[2]Echo feedback [gyr: 2 3 -6 0 6]", 0.2, 0.2, 0.85, 0.01) : si.smoo;
level    = hslider("[3]Level [acc: 2 0 -9.81 0 9.81]", 1, 0, 1, 0.01) : si.smoo;

// ---------------- ordinary controls
echoTime = hslider("[4]Echo time [unit:ms]", 330, 60, 1000, 1) : si.smoo;
wahMix   = hslider("[5]Wah mix", 0.8, 0, 1, 0.01) : si.smoo;

// wah on each channel, mixed with the dry signal; the crybaby boosts its
// resonance by up to 15 dB, hence the 0.15
wahStage = _ <: *(1 - wahMix), (ve.crybaby(wah) : *(wahMix * 0.15)) :> _;

// ping-pong echo: the feedback path swaps the channels at every repeat
pingPong = (si.bus(2), si.bus(2) :> par(i, 2, de.fdelay(65536, echoTime * ma.SR / 1000)))
         ~ (ro.cross(2) : par(i, 2, *(feedback)));
echo = par(i, 2, *(send * 0.6)) : pingPong;     // 0.6: room for the repeats

process = par(i, 2, wahStage)
        <: si.bus(2), echo
        :> par(i, 2, *(level * 0.8));
