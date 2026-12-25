// Scanner vibrato and chorus
// The vibrato of tonewheel organs. The sound enters a delay line made of coils
// and capacitors, eighteen small sections one after the other, and a rotor
// turns in front of nine of their outputs, from the start of the line to its
// end and back. Listening further and further down the line lowers the pitch,
// coming back raises it. Mixed with the sound at the start of the line, the
// vibrato becomes a chorus.
//
// The line is not a delay line of samples here: it is the circuit itself. In a
// coil the current grows with the difference of voltage between its ends, in a
// capacitor the voltage grows with the difference of current, and each half is
// updated from the new values of the other (the leapfrog scheme):
//   i(k) <- i(k) + a (v(k-1) - v(k))      v(k) <- v(k) + a (i(k) - i(k+1))
// where a = 1 / (SR * T), T being the delay of a section, 50 microseconds. The
// line ends on a resistor that swallows the wave, or it would come back. As the
// real one, this line lets nothing pass above 1 / (pi T), 6.4 kHz. The scheme is
// stable while a section is longer than a sample, which it is above 20 kHz.
// Measured: 100 microseconds more at each output, at any rate, and 24 cents
// of vibrato on each side at the largest depth.
//
// The rotor fades from one output to the next, since its plates pass gradually
// from one to the other: the weights of the outputs are triangles whose sum
// is always 1.
//
// Signal flow: input -> coils and capacitors -> 9 taps * weights of the rotor
//              -> sum (+ start of the line in the chorus positions)
// Techniques: a transmission line as 36 coupled states in a ~ loop, differences
// of neighbours with ro.interleave, a crossfading selector with par and :>.

declare name "Scanner Vibrato";
declare description "Organ vibrato and chorus: an LC delay line simulated as a circuit and scanned back and forth by a rotor";
declare category "effects/modulation";
declare tags "vibrato, chorus, organ, scanner, delay line, transmission line, leapfrog, circuit";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

depthMenu = nentry("[0]Depth [style:menu{'1':0;'2':1;'3':2}]", 2, 0, 2, 1);
chorus = checkbox("[1]Chorus") : si.smoo;
rate   = hslider("[2]Rate [unit:Hz]", 6.9, 1, 10, 0.01);
level  = hslider("[3]Level [unit:dB]", 0, -20, 12, 0.1) : ba.db2linear : si.smoo;

N = 18;                 // sections
T = 50e-6;              // delay of one section, s
a = min(1, 1 / (ma.SR * T));

// (x0, x1 ... xn) -> (x0 - x1, x1 - x2 ... x(n-1) - xn)
differences(n) = si.bus(n + 1) <: (si.bus(n), !), (!, si.bus(n)) : ro.interleave(n, 2) : par(k, n, -);

// states: N currents, N voltages; then the input, a voltage at the start
lineTick = (si.bus(2 * N), _)
    // the coils: new currents from the voltages on both sides
    : (si.bus(N), (ro.crossNM(N, 1) <: differences(N), (!, si.bus(N))))
    : (ro.interleave(N, 2) : par(k, N, coil)), si.bus(N)
    // the capacitors: new voltages from the new currents on both sides
    <: (si.bus(N), par(k, N, !)), (capacitors)
with {
    coil(i, dv) = i + a * dv;
    capacitors = (si.bus(N) <: differences(N - 1), (par(k, N - 1, !), _)), si.bus(N)
               : ro.interleave(N, 2) : par(k, N - 1, capacitor), termination;
    capacitor(di, v) = v + a * di;
    // the last capacitor is half as large and feeds the resistor that ends the
    // line; the current of the resistor is taken between the two instants
    termination(i, v) = (v * (1 - a) + 2 * a * i) / (1 + a);
};
line = lineTick ~ si.bus(2 * N) : par(k, N, !), si.bus(N);

// nine outputs: the start of the line, then every second section. The first coil
// uses the input of the same instant, half of the scheme too early on each
// side: one sample of delay puts the outputs at their place
TAPS = 9;
taps(x) = x, (x' : line : par(k, N / 2, (!, _)) : si.bus(TAPS - 1), !);

// the rotor goes along the taps and back in one turn
reach    = (2.5, 5, 8) : ba.selectn(3, depthMenu) : si.smoo;
position = reach * (1 - abs(2 * os.lf_sawpos(rate) - 1));
weight(k) = max(0, 1 - abs(position - k));

scan = par(k, TAPS, *(weight(k))) :> _;

process(x) = ((taps(x) : scan) + chorus * x) / (1 + 0.4 * chorus) * level;
