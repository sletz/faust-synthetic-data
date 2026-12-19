// 4 x 4 routing matrix
// Sends any of four inputs to any of four outputs, with a level for every
// crosspoint, like the routing matrix of an audio interface or a modular
// "matrix mixer". Each output is the weighted sum of all the inputs. The
// default settings route input n to output n (the identity), so the matrix
// starts transparent; feeding one input to several outputs, swapping
// channels or summing to mono is a matter of turning knobs. Four inputs,
// four outputs.
//
// Signal flow: in 1..4 -> split to every output column
//              -> crosspoint gains -> sum per output -> out 1..4
// Techniques: si.bus, <: to copy the inputs to every output, par of par
// over the crosspoints with knobs named and grouped by output (%o, %i
// labels), the default gain computed from the indices (identity), sum via
// :> per output and ro.interleave to bring each output's terms together,
// si.smoo on every crosspoint.

declare name "Routing Matrix";
declare description "4x4 matrix mixer with a level knob per crosspoint, identity routing by default";
declare category "utilities";
declare tags "routing, matrix, mixer, crosspoint, patchbay, bus";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

N = 4;

// gain from input i to output o; 1 on the diagonal by default
crosspoint(i, o) = hgroup("Matrix", vgroup("[%o]Out %on",
                       vslider("[%i]In %in [style:knob]", i == o, 0, 1, 0.01)))
                 : si.smoo
with {
    on = o + 1;
    in = i + 1;
};

// input i feeds every output column through its crosspoints:
// it produces N signals, one term for each output
row(i) = _ <: par(o, N, *(crosspoint(i, o)));

// N rows of N terms; interleaving gathers the N terms of each output
process = par(i, N, row(i)) : ro.interleave(N, N) : par(o, N, si.bus(N) :> _);
