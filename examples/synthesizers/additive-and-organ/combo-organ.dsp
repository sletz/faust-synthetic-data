// Combo organ
// A polyphonic transistor "combo" organ of the 1960s. Instead of sines, these
// organs used divider circuits that produced square-like waves in several
// footages; tabs switch the footages on, and a tone selector chooses
// between a soft flute voice (the squares heavily filtered) and a buzzy reed
// voice (the squares almost raw). A vibrato wobbles the pitch, and a bright
// switch adds a gentle high-shelf.
//
// Signal flow: freq * vibrato -> square waves at 16', 8', 4', 2' (tabs)
//              -> sum -> flute/reed low-pass -> bright shelf -> organ gate
//              -> gain
// Techniques: os.square (alias-suppressed) for the divider tones; checkbox
// tabs inside an hgroup; fi.lowpass with a cutoff that follows the note for
// a constant timbre across the keyboard; fi.high_shelf; os.osc vibrato;
// en.asr with short ramps for the organ gate.

declare name "Combo Organ";
declare description "Transistor combo organ with square-wave footages, flute/reed tone, vibrato and bright switch";
declare category "synthesizers/additive-and-organ";
declare tags "organ, combo organ, square wave, footage, vibrato, polyphonic";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";
declare options "[midi:on][nvoices:8]";

import("stdfaust.lib");

freq = hslider("freq [unit:Hz]", 261.63, 20, 4000, 0.01);
gain = hslider("gain", 0.6, 0, 1, 0.01);
gate = button("gate");

tab16 = checkbox("h:[0]Tabs/[0]16'") : si.smoo;
tab8  = 1 - checkbox("h:[0]Tabs/[1]8' Off") : si.smoo;   // on by default
tab4  = 1 - checkbox("h:[0]Tabs/[2]4' Off") : si.smoo;   // on by default
tab2  = checkbox("h:[0]Tabs/[3]2'") : si.smoo;
tone   = hslider("h:[1]Voice/[0]Flute - Reed", 0.6, 0, 1, 0.01) : si.smoo;
bright = checkbox("h:[1]Voice/[1]Bright") : si.smoo;
vibDepth = hslider("h:[1]Voice/[2]Vibrato Depth [unit:cent]", 15, 0, 50, 1) : si.smoo;
vibRate  = hslider("h:[1]Voice/[3]Vibrato Rate [unit:Hz]", 6, 3, 9, 0.1);

pitch = freq * 2 ^ (vibDepth * os.osc(vibRate) / 1200);

dividers = tab16 * os.square(pitch / 2)
         + tab8  * os.square(pitch)
         + tab4  * os.square(pitch * 2)
         + tab2  * os.square(pitch * 4);

// flute: cutoff near the fundamental; reed: cutoff many harmonics up
voicing = fi.lowpass(2, min(16000, freq * 2 ^ (1 + 4 * tone)));
brightness = fi.high_shelf(6 * bright, 3000);

organGate = en.asr(0.004, 1, 0.01, gate);

process = dividers : voicing : brightness : *(organGate * gain * 0.08);
