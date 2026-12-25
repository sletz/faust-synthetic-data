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
// inertia as si.smooth with ba.tau2pole on the speed, one environment for a rotor
// whose settings are replaced between brackets to make the horn and the drum.

declare name "Rotary Speaker";
declare description "Rotating horn and drum cabinet with Doppler, amplitude modulation, two microphones and rotor inertia";
declare category "effects/modulation";
declare tags "rotary, leslie, doppler, organ, crossover, stereo, modulation";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.1";

import("stdfaust.lib");

fast      = checkbox("h:[0]Rotary/[0]Fast");
hornLevel = hslider("h:[0]Rotary/[1]Horn Level", 0.8, 0, 1, 0.01) : si.smoo;
drumLevel = hslider("h:[0]Rotary/[2]Drum Level", 0.8, 0, 1, 0.01) : si.smoo;
micAngle  = hslider("h:[0]Rotary/[3]Mic Angle [unit:deg]", 90, 0, 180, 1) / 360 : si.smoo;
crossFreq = hslider("h:[0]Rotary/[4]Crossover [unit:Hz] [scale:log]", 800, 300, 2000, 1) : si.smoo;

MAXDELAY = 2 ^ 10; // samples: the largest swing (1.2 ms) at 192 kHz is 231

// A rotor, as an environment: `heard(mic)` is its sound for the microphone at
// the angle `mic`, in turns. Its settings have no default value: a rotor that
// forgets one, or misspells it, does not compile.
//   slow, quick  its two speeds, Hz       inertia  time constant of a change, s
//   swingMs      between the nearest and the farthest point, ms
//   amDepth      how much quieter it is when it faces away
rotor = environment {
    speed = select2(fast, slow, quick) : si.smooth(ba.tau2pole(inertia));

    heard(mic) = de.fdelay(MAXDELAY, delay) : *(gain)
    with {
        angle = 2 * ma.PI * (os.lf_sawpos(speed) + mic);
        // the source comes closer (shorter delay) when it faces the microphone
        delay = (1 - cos(angle)) * swingMs / 2 * ma.SR / 1000 + 1;
        gain  = 1 - amDepth * (1 - cos(angle)) / 2;
    };
};

// the horn is light and fast, the drum heavy and slower; the swing is twice the
// radius (15 and 20 cm) over the speed of sound
horn = rotor[slow = 0.83; quick = 6.7; inertia = 0.7; swingMs = 0.9; amDepth = 0.5;];
drum = rotor[slow = 0.67; quick = 5.9; inertia = 3.5; swingMs = 1.2; amDepth = 0.3;];

// one microphone: the horn and the drum at the same angle
mic(m) = fi.crossover2LR4(crossFreq)
       : (drum.heard(m) : *(drumLevel)), (horn.heard(m) : *(hornLevel))
       :> *(0.8);

process(l, r) = (l + r) / 2 <: mic(0), mic(micAngle);
