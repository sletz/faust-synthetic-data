// Trumpet with lips
// A trumpet written from the physics of its three parts. The lips are a mass on a
// spring that the breath pushes open: a valve that opens and closes at each
// period. The tube has resonances close to a harmonic series, and the lips lock
// on one of them. The bell sends the long waves back and lets the short ones out.
//
// A trumpet has only seven lengths of tube. The player gets the other notes by
// changing harmonic, with the lips: from the second to the eighth here. For a
// key, the program takes the lowest harmonic that reaches it, then lowers it
// with the valves by 0 to 6 semitones (the gap from the second harmonic to
// the third is 7). Two notes with the same fingering differ by the lips alone.
//
// The flow between the lips goes with the square root of the pressure across
// them, and this pressure depends on the flow, because the tube resists. With
// d = mouth - 2 * (wave that comes back), a = Z * area * sqrt(2 / RHO) and
// p = what is left across the lips, |p| + a * sqrt(|p|) = |d|: an equation of the
// second degree in sqrt(|p|), solved on every sample, without a delay in the loop.
//
// Lips that the breath opens play above their own frequency and a little above the
// resonance. How far depends on the breath and on the harmonic: the
// player corrects this without thinking. Here `embouchure` does it. Its numbers
// come from a map of the model (30 tensions, 5 pressures, 6 harmonics): they
// follow the line where every note is 50 cents above its resonance, inside the
// region where the right harmonic speaks. The tube is cut 50 cents lower.
//
// A loud wave gets steeper in the tube (see brassy-wave-steepening.dsp): this is
// what makes fortissimo brassy. From the softest to the loudest A4, the centroid of the
// spectrum goes from 1260 to 2240 Hz; with `lead` at 0, from 1100 to 1390 Hz only.
// The notes from F3 to A5 are within 10 cents up to mezzo forte, and within 25 cents
// at the loudest.
//
// Signal flow: gate -> breath -> lips <-> tube (delay, steeper when loud) <->
//              bell -> what the bell does not send back -> output
// Techniques: a recursion on three signals (position and speed of the lips,
// returning wave), a quadratic solved in closed form, an all-pass filter in the
// loop that turns odd resonances into a harmonic series, pattern matching over
// a list of harmonics, a loop length corrected for the phase of its filters.
// After Adachi and Sato, "Trumpet sound simulation using a two-dimensional lip
// vibration model" (1996), and Fletcher and Rossing, "The Physics of
// Musical Instruments".

declare name "Lip-Reed Trumpet";
declare description "Trumpet from its physics: lips as a mass-spring valve, seven tube lengths, harmonics, a bell and nonlinear propagation";
declare category "physical-models/winds-and-brass";
declare tags "trumpet, brass, lip reed, waveguide, valves, harmonics, bell, wave steepening, monophonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:1]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 349.23, 165, 1050, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

dynamics = hslider("[0]Dynamics [tooltip:from piano to fortissimo; the velocity adds to it]", 0.4, 0, 1, 0.01) : si.smoo;
vibrato  = hslider("[1]Vibrato [unit:cents]", 12, 0, 60, 0.1) : si.smoo;
slur     = hslider("[2]Slur [unit:ms][tooltip:time for the lips and the valves to go to another note]", 25, 5, 100, 1) / 1000;
air      = hslider("[3]Air noise", 0.03, 0, 0.2, 0.001) : si.smoo;
level    = hslider("[4]Level [unit:dB]", -6, -40, 6, 0.1) : ba.db2linear : si.smoo;

// --- the instrument, in SI units
RHO = 1.18;                         // density of the air, kg/m3
C   = 343;                          // speed of sound, m/s
P0  = 101325;                       // pressure of the atmosphere, Pa
Z   = RHO * C / (ma.PI * 0.0058 ^ 2);     // impedance of a tube 11.6 mm wide
OPEN_TUBE = 116.54;                 // Hz: 1 / (time there and back), B flat 2
WIDTH = 0.012;                      // m, of the lips
REST  = 0.0004;                     // m, between the lips at rest
STIFF = 8000000;                    // Pa for each metre of opening
LIP_Q = 10;

// --- fingering: the lowest harmonic of the open tube that reaches the note
harmonicOf(f) = pick((2, 3, 4, 5, 6, 8))
with {
    pick((h, hs)) = ba.if(f < h * OPEN_TUBE * ba.semi2ratio(0.5), h, pick(hs));
    pick(h) = h;
};
harmonic = harmonicOf(freq);
resonance = freq * ba.cent2ratio(-50);      // of the tube, under the note

// a value that glides during a slur, and takes its place at once when a note
// starts from silence
glide(x) = (\(y).(ba.if((gate > 0) & (gate' > 0), y + (x - y) * (1 - ba.tau2pole(slur / 3)), x))) ~ _;

// --- the player: pressure in the mouth, from 2 to 9 kPa, and tension of the lips
bend = ba.cent2ratio(vibrato * os.osc(5.3) * swell)
with { swell = en.asr(0.6, 1, 0.1, gate); };
steady = 2000 * 4.5 ^ min(1, 0.65 * dynamics + 0.5 * gain);
// the tongue lets go in 3 ms, with more air for the first 60 ms: the lips take
// about 0.1 s to swing fully, twice as much with a slow and even breath
tongue = en.asr(0.003, 1, 0.05, gate) * (1 + 0.6 * en.ar(0.001, 0.06, gate));
mouth = steady * tongue * (1 + air * no.noise);

embouchure(h) = 0.784 + 0.0033 * h - (0.0414 + 0.0017 * h) * l + 0.0121 * l * l
with { l = log(steady / 4000); };
lipFreq = glide(resonance * embouchure(harmonic)) * bend;

// one sample of the lips: position y, speed v, and the wave they send; `back` is
// the wave that returns from the bell. Closed, they are stiffer and lose more.
lips(y, v, back) = y + newV / ma.SR, newV, sent
with {
    d = mouth - 2 * back;
    a = Z * WIDTH * max(0, y) * sqrt(2 / RHO);
    root = (sqrt(a * a + 4 * abs(d)) - a) / 2;
    flow = ma.signum(d) * a * root;                 // times Z: a pressure
    sent = back + flow;
    across = d - flow;                              // mouth minus mouthpiece
    w = 2 * ma.PI * lipFreq;
    firm = 1 + 3 * (y < 0);
    newV = v + (w * w * (across / STIFF + REST - y * firm) - w / LIP_Q * v * firm) / ma.SR;
};

// --- the bell. It sends back what is under 1500 Hz, inverted as at any open
// end. An inverted wave gives odd resonances; the bell and the mouthpiece of a real
// brass bring them to 2, 3, 4, 5... times the same frequency. An all-pass
// filter does it here: above FOLD it inverts the wave once more.
CUTOFF = 1500;
FOLD   = 0.6 * OPEN_TUBE;
pole = exp(-2 * ma.PI * CUTOFF / ma.SR);
returned = *(1 - pole) : + ~ *(pole);
t = tan(ma.PI * FOLD / ma.SR);
folded = fi.tf1((t - 1) / (t + 1), 1, (t - 1) / (t + 1));
// the angle that these two filters take from a wave of frequency f
lag(f) = atan2(pole * sin(w), 1 - pole * cos(w)) + 2 * atan(tan(w / 2) / t)
with { w = 2 * ma.PI * f / ma.SR; };

// --- the tube: samples there and back, for the harmonic to fall on the resonance
length = glide((harmonic + 0.5 - lag(resonance) / (2 * ma.PI)) * ma.SR / resonance);
// crests gain this part of the way, per Pa, over the half of the loop that
// goes to the bell
lead = 0.5 * 2.4 / 2.8 / P0;

toBell(sent) = readAt(length - 1 - min(0.05 * length, max(-0.05 * length, lead * length * readAt(length - 1))))
with { readAt(n) = de.fdelay3(4096, n, sent); };

trumpet = loop ~ (_, _, _) : !, !, !, _
with {
    loop(y, v, sent) = lips(y, v, back), arriving - inside
    with {
        arriving = toBell(sent);
        inside = returned(arriving);
        back = -0.95 * folded(inside);
    };
};

// the bell sends its high harmonics forward: 6 dB per octave more, up to CUTOFF
process = trumpet / 4000 : fi.highpass(1, CUTOFF) : *(level);
