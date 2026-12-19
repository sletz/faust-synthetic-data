// Rotary speaker
// A model of the rotating loudspeaker cabinet used with tonewheel organs. A
// crossover splits the sound: the highs go to a spinning horn, the lows to a
// spinning drum (a rotor in front of a woofer). As each rotor turns, the
// source moves towards and away from the listener, which shifts the pitch
// (Doppler effect, modelled by a delay that grows and shrinks) and changes
// the level (amplitude modulation). Two microphones on either side of the
// cabinet see the rotors a quarter turn apart, which makes the stereo image
// swirl. The speed switch moves between "chorale" (slow) and "tremolo"
// (fast); the light horn reaches its new speed in about a second, the heavy
// drum takes several seconds, which gives the famous speed-up and slow-down.
//
// Signal flow: (L + R) / 2 -> crossover (800 Hz) -> horn: Doppler delay + AM
//              per mic; drum: Doppler delay + AM per mic -> sum per mic
//              -> L, R
// Techniques: fi.crossover2LR4 (4th-order Linkwitz-Riley), de.fdelay driven
// by sin/cos of the rotor angle, os.lf_sawpos as the rotor angle, rotor
// inertia as si.smooth with ba.tau2pole on the speed, par over the two mics.

declare name "Rotary Speaker";
declare description "Rotating horn and drum cabinet with Doppler, amplitude modulation, two microphones and rotor inertia";
declare category "effects/modulation";
declare tags "rotary, leslie, doppler, organ, crossover, stereo, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

fast      = checkbox("h:[0]Rotary/[0]Fast");
hornLevel = hslider("h:[0]Rotary/[1]Horn Level", 0.8, 0, 1, 0.01) : si.smoo;
drumLevel = hslider("h:[0]Rotary/[2]Drum Level", 0.8, 0, 1, 0.01) : si.smoo;
micAngle  = hslider("h:[0]Rotary/[3]Mic Angle [unit:deg]", 90, 0, 180, 1) / 360 : si.smoo;
crossFreq = hslider("h:[0]Rotary/[4]Crossover [unit:Hz] [scale:log]", 800, 300, 2000, 1) : si.smoo;

MAXDELAY = 2 ^ 10; // samples: the largest swing (1.2 ms) at 192 kHz is 231

// rotor speeds in Hz (slow, fast), the time constant of their inertia,
// their Doppler swing (ms between nearest and farthest) and their AM depth;
// horn: light and fast; drum: heavy and slower
horn = (0.83, 6.7, 0.7, 0.9, 0.5);   // swing: 2 x 15 cm radius / speed of sound
drum = (0.67, 5.9, 3.5, 1.2, 0.3);   // swing: 2 x 20 cm radius / speed of sound

// one rotor as heard by the microphone at angle `mic` (in turns)
rotor(params, mic) = de.fdelay(MAXDELAY, delay) : *(gain)
with {
    slow    = ba.take(1, params);
    quick   = ba.take(2, params);
    inertia = ba.take(3, params);
    swingMs = ba.take(4, params);
    amDepth = ba.take(5, params);

    speed = select2(fast, slow, quick) : si.smooth(ba.tau2pole(inertia));
    angle = 2 * ma.PI * (os.lf_sawpos(speed) + mic);

    // the source comes closer (shorter delay) when it faces the microphone
    delay = (1 - cos(angle)) * swingMs / 2 * ma.SR / 1000 + 1;
    gain  = 1 - amDepth * (1 - cos(angle)) / 2;
};

// one microphone: the horn and the drum at the same angle
mic(m) = fi.crossover2LR4(crossFreq)
       : (rotor(drum, m) : *(drumLevel)), (rotor(horn, m) : *(hornLevel))
       :> *(0.8);

process(l, r) = (l + r) / 2 <: mic(0), mic(micAngle);
