// Spectral slope filter
// Gives the spectrum a constant slope in dB per octave, chosen freely
// between -6 and +6 dB/octave, over a band set by a low and a high limit:
// -3 dB/octave turns white noise into pink noise, -6 into brown noise,
// +3 brightens a dull recording evenly across the whole band. A one-pole
// filter can only give -6 or 0 dB/octave; the fractional slopes come from
// fi.spectral_tilt, a chain of real pole-zero pairs spaced exponentially
// across the band (J. O. Smith and H. F. Smith, "Closed Form Fractional
// Integration and Differentiation via Real Exponentially Spaced Pole-Zero
// Pairs", 2016). The filter has unit gain at DC; a gain computed from the
// slope brings the pivot frequency back to 0 dB, so that changing the
// slope tilts the sound around the pivot instead of changing its level.
//
// Signal flow: input -> fi.spectral_tilt(8 sections, low, high - low, alpha)
//              -> pivot compensation -> output level -> output
// Techniques: fi.spectral_tilt with smoothed controls, dB/octave converted
// to the slope alpha (ln magnitude per ln frequency: alpha = slope / 6.02),
// a closed-form gain (pivot / low)^(-alpha) that recenters the response,
// par() for stereo.

declare name "Spectral Slope Filter";
declare description "Stereo fractional-slope filter from -6 to +6 dB/octave (pinking, browning, tilting) with a fixed pivot";
declare category "effects/filters-and-eq";
declare tags "spectral tilt, pink noise, fractional filter, slope, tone, stereo";
declare author "faust-synthetic-data";
declare license "MIT";
declare version "1.0";

import("stdfaust.lib");

slope = hslider("[0]Slope [unit:dB/oct] [tooltip:-3 makes white noise pink]", -3, -6, 6, 0.1) : si.smoo;
low   = hslider("[1]Low limit [unit:Hz] [scale:log]", 30, 10, 500, 1) : si.smoo : max(10);   // smoo starts at 0
high  = hslider("[2]High limit [unit:Hz] [scale:log]", 12000, 2000, 18000, 1) : si.smoo : max(2000);
pivot = hslider("[3]Pivot [unit:Hz] [scale:log]", 1000, 100, 8000, 1) : si.smoo : max(100);
level = hslider("[4]Output [unit:dB]", -3, -24, 6, 0.1) : ba.db2linear : si.smoo;

// ln magnitude per ln frequency: 1 neper per neper is 20 log10(2) = 6.02 dB/octave
alpha = slope / (20 * log10(2));

// inside the band the response is close to (f / low)^alpha, so this gain
// puts the pivot at 0 dB (the pivot is kept inside the band)
recenter = pow(max(low, min(high, pivot)) / low, 0 - alpha);

slopeFilter = fi.spectral_tilt(8, low, max(high - low, 100), alpha) : *(recenter * level);

process = par(c, 2, slopeFilter);
