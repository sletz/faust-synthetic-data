// Telephone and radio band-limit
// The voice-through-a-device effect of film and radio production. Four
// devices are modelled by their pass band, their clipping and their noise:
// - telephone: the 300 Hz - 3.4 kHz band of the analog phone line, mild
//   saturation, a little line hiss;
// - AM radio: a wider 100 Hz - 4.5 kHz band, soft saturation, more hiss;
// - walkie-talkie: a narrow 500 Hz - 2.8 kHz band, hard clipping, loud hiss;
// - megaphone: 600 Hz - 4 kHz with a strong horn resonance near 1.6 kHz.
// The noise is filtered into the same band, as it would be on a real line,
// and a mains hum (50 or 60 Hz with its odd harmonics) can be added.
// Every device setting is a small table of constants; switching device
// glides between them instead of clicking.
//
// Signal flow: input -> drive -> saturation (amount per device) -> band-pass
//   -> compensated horn resonance (megaphone) -> + band-limited hiss -> + hum -> level
// Techniques: ba.selectn on lists of constants (one list per parameter)
// followed by si.smoo, fi.bandpass (Butterworth, order 4), fi.peak_eq, a
// blend of soft (ma.tanh) and hard clipping, os.osc for the hum.

declare name "Telephone and Radio";
declare description "Telephone, AM radio, walkie-talkie and megaphone band-limit with saturation, hiss and hum";
declare category "effects/lo-fi";
declare tags "telephone, radio, walkie-talkie, megaphone, band-pass, lo-fi, noise, hum";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

device = nentry("[0]Device [style:menu{'telephone':0;'AM radio':1;'walkie-talkie':2;'megaphone':3}]", 0, 0, 3, 1);
drive  = hslider("[1]Drive [unit:dB]", 6, 0, 30, 0.1) : ba.db2linear : si.smoo;
noise  = hslider("[2]Noise [unit:dB]", 0, -40, 12, 0.1) : ba.db2linear : si.smoo;
hum    = hslider("[3]Hum [unit:dB]", -70, -70, -20, 0.1) : ba.db2linear : si.smoo;
mains  = nentry("[4]Mains [unit:Hz] [style:menu{'50 Hz':50;'60 Hz':60}]", 50, 50, 60, 10);
level  = hslider("[5]Level [unit:dB]", -3, -30, 6, 0.1) : ba.db2linear : si.smoo;

// One value per device, in menu order, smoothed when the device changes
setting(list) = list : ba.selectn(4, device) : si.smoo;

lowEdge  = setting((300, 100, 500, 600));     // Hz
highEdge = setting((3400, 4500, 2800, 4000)); // Hz
hardness = setting((0.1, 0.0, 0.8, 0.4));     // 0 = soft clip, 1 = hard clip
hissDb   = setting((-60, -46, -36, -56));     // dB
hornDb   = setting((0, 0, 0, 12));            // dB at 1.6 kHz

saturate(x) = (1 - hardness) * ma.tanh(x) + hardness * max(-1, min(1, x));

band = fi.bandpass(2, lowEdge, highEdge);

hiss = no.noise * ba.db2linear(hissDb) * noise : band;

humTone = (os.osc(mains) + 0.5 * os.osc(3 * mains) + 0.25 * os.osc(5 * mains)) * hum;

// the horn boost is compensated, so that the megaphone is not louder
horn = fi.peak_eq(hornDb, 1600, 500) : *(ba.db2linear(0 - hornDb));

process = *(drive) : saturate : band : horn
        : +(hiss) : +(humTone) : *(level) : *(0.7);
