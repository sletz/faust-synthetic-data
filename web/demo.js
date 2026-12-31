// What the page plays with each program: the sounds sent to an effect, the
// notes sent to an instrument, and how the outputs reach two loudspeakers.
// Nothing here needs a browser: scripts/check_web.mjs --demo plays it too.

/** The test sounds: loops of 8 s on the same four bars (make_web_sounds.py). */
export const SOUNDS = {
    drums: "Drums", guitar: "Nylon guitar", riff: "Guitar riff", keys: "Electric piano",
    bass: "Bass", synth: "Synth chords", voice: "Voice", trumpet: "Trumpet",
};

const id = (e) => e.path.replace(/^examples\/|\.dsp$/g, "");
const pick = (table, key) => {
    for (const [k, v] of Object.entries(table)) if (key.startsWith(k)) return v;
};

// The first line whose name starts the path of the program wins.
const INPUTS = {
    "effects/spectral/channel-vocoder": ["voice", "synth"],
    "effects/dynamics/sidechain-ducker": ["synth", "drums"],
    "utilities/crossfader": ["drums", "keys"],
    "spatial/musicians-in-a-hall": ["trumpet", "guitar", "keys", "bass"],
    "interfaces/osc-mixer": ["drums", "bass", "guitar", "trumpet"],
    "utilities/four-channel-mixer": ["drums", "bass", "guitar", "trumpet"],
    "utilities/channel-router": ["drums", "bass", "guitar", "trumpet"],
    "utilities/routing-matrix": ["drums", "bass", "guitar", "trumpet"],
    "analysis/tuner": ["trumpet"], "analysis/stereo": ["synth"], "analysis": ["drums"],
    "control/motor-with-brake": ["keys"], "control": ["synth"],
    "effects/amps-and-pedals/bass": ["bass"], "effects/amps-and-pedals/guitar-pickup": ["riff"],
    "effects/amps-and-pedals": ["riff"],
    "effects/delays/ducking": ["guitar"], "effects/delays/comb": ["drums"], "effects/delays": ["keys"],
    "effects/distortion/brassy": ["trumpet"], "effects/distortion/polyphase": ["riff"],
    "effects/distortion/chebyshev": ["keys"], "effects/distortion/wavefolder": ["bass"],
    "effects/distortion/tape": ["keys"], "effects/distortion/oversampled": ["synth"], "effects/distortion/adaa": ["drums"],
    "effects/distortion": ["riff"],
    "effects/dynamics/de-esser": ["voice"], "effects/dynamics/channel": ["voice"], "effects/dynamics": ["drums"],
    "effects/filters-and-eq/hum": ["riff"], "effects/filters-and-eq/fir": ["drums"], "effects/filters-and-eq/graphic": ["drums"],
    "effects/filters-and-eq/exact": ["drums"], "effects/filters-and-eq/linkwitz": ["drums"],
    "effects/filters-and-eq": ["synth"],
    "effects/lo-fi/telephone": ["voice"], "effects/lo-fi/vinyl": ["keys"], "effects/lo-fi": ["drums"],
    "effects/modulation/rotary": ["synth"], "effects/modulation/scanner": ["synth"],
    "effects/modulation/ring": ["voice"], "effects/modulation": ["keys"],
    "effects/pitch-and-time/beat": ["drums"], "effects/pitch-and-time/looper": ["guitar"],
    "effects/pitch-and-time/freeze": ["guitar"], "effects/pitch-and-time": ["voice"],
    "effects/reverbs/spring": ["riff"], "effects/reverbs/shimmer": ["guitar"], "effects/reverbs/shoebox": ["trumpet"],
    "effects/reverbs/sleeping": ["drums"], "effects/reverbs": ["guitar"],
    "effects/spectral/frequency": ["voice"], "effects/spectral": ["drums"],
    "generative": ["guitar"], "interfaces/meters": ["drums"], "interfaces/hardware": ["riff"], "interfaces": ["guitar"],
    "physical-models": ["drums"], "spatial/doppler": ["trumpet"], "spatial/stereo-width": ["synth"],
    "spatial": ["guitar"], "synthesizers/voice-and-formant/talkbox": ["synth"], "synthesizers": ["voice"],
    "utilities": ["drums"],
};

/** The sounds of an effect: one for all its inputs, or one for each (each pair of the crossfader). */
export const inputsOf = (e) => e.inputs ? pick(INPUTS, id(e)) || ["guitar"] : [];

/** The names of the inputs, where they do not have the same role. */
export const INPUT_NAMES = {
    "effects/spectral/channel-vocoder": ["Voice (modulator)", "Carrier"],
    "effects/dynamics/sidechain-ducker": ["Program", "Key"],
    "utilities/crossfader": ["Deck A", "Deck B"],
};
export const inputNames = (e) => INPUT_NAMES[id(e)] || inputsOf(e).map((_, i) => inputsOf(e).length > 1 ? `Input ${i + 1}` : "Input");

/** Said under the title when the program does nothing by itself. */
const TIPS = {
    "effects/pitch-and-time/freeze": "Turn Freeze on while the guitar plays.",
    "effects/pitch-and-time/looper": "Turn Record on, wait for a bar or two, turn it off: the loop starts.",
    "effects/pitch-and-time/beat-repeater": "Turn Repeat on to catch the beat.",
    "interfaces/motion-wah-echo": "On a phone, allow the motion sensors and tilt it.",
    "interfaces/mobile-sensors": "On a phone, allow the motion sensors, tilt it and shake it.",
    "utilities/channel-router": "Each input plays another instrument: choose a routing and watch the four outputs.",
    "utilities/routing-matrix": "Each input plays another instrument: turn the knobs and watch the four outputs.",
    "effects/filters-and-eq/hum-remover": "Raise Test Hum: nothing is heard of it, until you bring Harmonics down to 1 or turn Listen on.",
    "effects/delays/tape-varispeed-delay": "Move Speed while it plays: the echo bends, holds, and comes back one delay later.",
    "effects/filters-and-eq/graphic-eq-10band": "All the bands are flat: move the faders.",
    "effects/filters-and-eq/parametric-eq-4band": "All the bands are flat: raise a gain, then move its frequency.",
};
export const tipOf = (e) => TIPS[id(e)] || "";

// ---------------------------------------------------------------- outputs

const ring = (n, first) => Array.from({ length: n }, (_, k) => -Math.sin((first + k * 360 / n) * Math.PI / 180));
const PLACES = {
    "spatial/foa-square-decoder": [-1, 1, 1, -1],                 // FL FR BR BL
    "spatial/hoa-ring-panner": ring(8, 0),                        // counter-clockwise from the front
    "spatial/vbap-ring-8": ring(8, 0),
    "spatial/wfs-line-array": Array.from({ length: 8 }, (_, k) => k / 3.5 - 1),
};
/** Where each output goes between left (-1) and right (1). */
export const placesOf = (e) => PLACES[id(e)]
    || (e.outputs === 1 ? [0] : Array.from({ length: e.outputs }, (_, k) => k % 2 ? 1 : -1));

/** Outputs that are not sound but control signals, and what they drive here. */
const MONITORS = {
    "analysis/envelope-follower": { kind: "level", note: "The output is a control signal: here it opens a steady tone." },
    "control/random-modulators": { kind: "pitch", note: "The four outputs are control signals: here each one bends the pitch of a tone." },
    "analysis/onset-detector": { kind: "trigger", note: "The second output is a trigger: here it plays a tick over the sound." },
};
export const monitorOf = (e) => MONITORS[id(e)];

// ------------------------------------------------------------------ notes

export const items = (ui) => ui.flatMap((i) => i.items ? items(i.items) : [i]);
const hz = (n) => 440 * 2 ** ((n - 69) / 12);
const find = (list, label) => list.find((i) => i.label === label);
const metaOf = (i, key) => (i.meta || []).find((m) => key in m)?.[key];

// Programs that are not polyphonic, and play notes all the same: which
// controls make the pitch of a note.
const PITCH = {
    "control/adsr-from-primitives": (n) => ({ Frequency: hz(n) }),
    "control/multi-stage-envelope": (n) => ({ Frequency: hz(n) }),
    "interfaces/ui-layout-showcase": (n) => ({ Pitch: hz(n) }),
    "synthesizers/drums/tom-conga": (n) => ({ Tune: hz(n) }),
    "interfaces/eurorack-cv-voice": (n) => ({ Pitch: n - 24 }),
    // the lowest partial of B flat that reaches the note within seven positions
    "physical-models/winds-and-brass/slide-trombone": (n) => {
        for (let p = 2; p <= 8; p++) {
            const position = 34 + 12 * Math.log2(p) - n + 1;
            if (position >= 0.8) return { "Partial": p, "Slide position": Math.min(7, Math.max(1, position)) };
        }
        return { "Partial": 8, "Slide position": 1 };
    },
};

/**
 * How notes reach the program, or null if it takes none.
 * `dsp` has keyOn, keyOff and setParamValue, as every faustwasm node has.
 */
export function playerOf(e, ui, dsp, onChange = () => { }) {
    const list = items(ui);
    const set = (i, v) => { dsp.setParamValue(i.address, v); onChange(i.address, v); };
    if (e.voices) {
        const freq = find(list, "freq");
        const mono = e.voices === 1;
        const held = [];
        return {
            pitched: !!freq, low: freq ? freq.min : 0, high: freq ? freq.max : 2e4,
            center: !freq ? 60 : freq.init === 440 && freq.max >= 20000 ? 60 : Math.round(69 + 12 * Math.log2(freq.init / 440)),
            on(n, v) {
                if (mono && held.length) dsp.keyOff(0, held.at(-1), 0);
                if (mono) held.push(n);
                dsp.keyOn(0, n, v);
            },
            off(n) {
                if (!mono) return dsp.keyOff(0, n, 0);
                const top = held.at(-1) === n;
                const at = held.lastIndexOf(n);
                if (at >= 0) held.splice(at, 1);
                if (top) dsp.keyOff(0, n, 0);
            },
        };
    }
    const keys = new Map(list.filter((i) => /^key \d+/.test(metaOf(i, "midi") || "")).map((i) => [+metaOf(i, "midi").slice(4), i]));
    if (keys.size) return {
        pitched: true, low: hz(Math.min(...keys.keys())), high: hz(Math.max(...keys.keys())), center: 60,
        on(n, v) { if (keys.has(n)) set(keys.get(n), v); },
        off(n) { if (keys.has(n)) set(keys.get(n), 0); },
    };
    const gate = list.find((i) => /^(button|checkbox)$/.test(i.type) && /^gate$/i.test(i.label));
    if (!gate || e.inputs) return null;
    const pitch = PITCH[id(e)];
    let last = null, timer = 0;
    const range = pitch && find(list, Object.keys(pitch(60))[0]);
    const inHz = range && range.max > 60;
    return {
        pitched: !!pitch, low: inHz ? range.min : 58, high: inHz ? range.max : 470,
        center: !inHz ? 48 : Math.round(69 + 12 * Math.log2(range.init / 440)),
        on(n) {
            clearTimeout(timer);
            if (pitch) for (const [label, v] of Object.entries(pitch(n))) set(find(list, label), v);
            const again = last !== null;
            last = n;
            // a new note needs the gate to have been seen closed
            if (again && !dsp.offline) { set(gate, 0); timer = setTimeout(() => set(gate, 1), 12); }
            else set(gate, 1);
        },
        off(n) { if (last === n) { clearTimeout(timer); last = null; set(gate, 0); } },
    };
}

// Phrases: [time, interval from the center, length, velocity], in beats of 0.5 s.
const seq = (step, length, list, v = 90) => list.flatMap((n, k) => n === null ? [] : [[k * step, n, length, v - (k % 4 ? 15 : 0)]]);
const chords = (list, each, length, v = 80) => list.flatMap((c, k) => c.map((n) => [k * each, n, length, v]));
const AM = [[-3, 0, 4], [-7, -3, 0], [-5, 0, 4], [-5, -1, 2]];
const PHRASES = {
    line: { beats: 16, notes: [[0, 0, 1.4, 90], [1.5, 3, .45, 80], [2, 5, .9, 95], [3, 3, .9, 80], [4, 0, 1.9, 90], [6, -2, .9, 80], [7, -5, .9, 85],
        [8, 0, .9, 95], [9, 3, .9, 85], [10, 7, 1.4, 105], [11.5, 5, .45, 85], [12, 3, .9, 85], [13, 5, .9, 80], [14, 0, 1.6, 90]] },
    pluck: { beats: 16, notes: seq(.5, 1.9, [0, 7, 12, 15, 19, 15, 12, 7, -4, 3, 8, 12, 15, 12, 8, 3, -5, 2, 7, 10, 14, 10, 7, 2, -2, 5, 10, 14, 17, 14, 10, 5]) },
    strike: { beats: 16, notes: seq(1, .9, [0, 7, 12, 7, 3, 7, 15, 12, -2, 5, 10, 5, 7, 5, 3, -2], 100) },
    bell: { beats: 16, notes: [[0, 0, 1, 100], [3, 7, 1, 75], [6, -5, 1, 90], [10, 3, 1, 85], [13, 12, 1, 60]] },
    gong: { beats: 16, notes: [[0, 0, 1, 90], [8, 0, 1, 120]] },
    chords: { beats: 16, notes: chords(AM, 4, 3.6) },
    comp: { beats: 16, notes: AM.flatMap((c, k) => c.flatMap((n) => [[4 * k, n, 1.2, 90], [4 * k + 1.5, n, .4, 65], [4 * k + 2.5, n, 1, 78]])) },
    stabs: { beats: 16, notes: AM.flatMap((c, k) => c.flatMap((n) => [[4 * k, n, .8, 105], [4 * k + 1.5, n, .4, 85], [4 * k + 2, n, 1.7, 95]])) },
    arp: { beats: 8, notes: seq(.25, .22, [0, 12, 3, 15, 7, 19, 12, 24, 0, 12, 3, 15, 7, 19, 12, 24, -4, 8, 0, 12, 3, 15, 8, 20, -2, 10, 2, 14, 5, 17, 10, 22]) },
    acid: { beats: 8, notes: [[0, 0, .2, 120], [.25, 0, .2, 80], [.5, 12, .3, 80], [.75, 0, .2, 80], [1.25, 3, .2, 120], [1.5, 0, .2, 80], [1.75, 10, .45, 90],
        [2, 12, .2, 80], [2.5, 0, .2, 120], [2.75, 0, .2, 80], [3, 7, .3, 80], [3.25, 5, .2, 80], [3.5, 3, .2, 120], [3.75, 0, .2, 80]].flatMap((n) => [n, [n[0] + 4, ...n.slice(1)]]) },
    slap: { beats: 16, notes: [5, 1, 8, 3].flatMap((r, k) => [[0, 0, .8, 115], [1, 0, .3, 80], [1.5, 12, .4, 105], [2.5, 7, .4, 85], [3, 10, .4, 85], [3.5, 12, .4, 100]]
        .map(([t, n, d, v]) => [4 * k + t, r + n, d, v])) },
    beat: { beats: 8, notes: [[0, 0, .2, 115], [.75, 0, .2, 70], [1, 3, .2, 90], [2, 0, .2, 110], [2.5, 5, .2, 85], [3, 3, .2, 95], [3.5, 0, .2, 70],
        [4, 0, .2, 115], [4.75, 5, .2, 75], [5, 3, .2, 90], [5.5, 0, .2, 75], [6, 0, .2, 110], [6.5, 7, .2, 90], [7, 5, .2, 90], [7.5, 3, .2, 80]] },
    // from the low keys to the high ones and back, softer then louder
    swell: { beats: 16, notes: [-24, -17, -12, -5, 0, 7, 12, 19, 24, 19, 12, 7, 0, -5, -12, -24].map((n, k) => [k, n, 1.8, 24 + 13 * (k % 8)]) },
    pulse: { beats: 4, notes: [0, 1, 2, 3].map((t) => [t, 0, .5, 100]) },
    slow: { beats: 8, notes: [[0, 0, 2.6, 100], [4, 3, 2.6, 90]] },
    drop: { beats: 6, notes: [[0, 0, .5, 100]] },
};
const PHRASE_OF = {
    "control/adsr": "pulse", "control/multi-stage": "slow", "control/rate-level": "slow", "control/modulation": "chords", "control/keyboard": "swell", "control": "line",
    "interfaces/soundfile-sampler": "strike", "interfaces/eurorack": "beat", "interfaces/ui-layout": "slow", "interfaces/poly": "comp", "interfaces": "line",
    "physical-models/mass-interaction/bouncing": "drop", "physical-models/mass-interaction/membrane": "beat", "physical-models/mass-interaction/rattle": "strike",
    "physical-models/mass-interaction": "pluck",
    "physical-models/percussion-modal/counted": "gong", "physical-models/percussion-modal/modal-bell": "bell", "physical-models/percussion-modal/rectangular": "bell",
    "physical-models/percussion-modal/circular": "beat", "physical-models/percussion-modal/djembe": "beat",
    "physical-models/percussion-modal/reed": "comp", "physical-models/percussion-modal/tine": "comp", "physical-models/percussion-modal": "pluck",
    "physical-models/strings/bowed": "line", "physical-models/strings/stick": "line", "physical-models/strings/scanned": "slap",
    "physical-models/strings/hammered": "comp", "physical-models/strings/sitar": "strike", "physical-models/strings": "pluck",
    "physical-models/winds-and-brass/organ": "chords", "physical-models": "line",
    "synthesizers/additive-and-organ/additive-bell": "bell", "synthesizers/additive-and-organ/spectral": "strike", "synthesizers/additive-and-organ": "chords",
    "synthesizers/drums/kick": "pulse", "synthesizers/drums": "beat",
    "synthesizers/fm-and-pm/fm-bell": "bell", "synthesizers/fm-and-pm/fm-electric": "comp", "synthesizers/fm-and-pm/eight": "slap", "synthesizers/fm-and-pm": "strike",
    "synthesizers/oscillators/chiptune": "arp", "synthesizers/oscillators/supersaw": "chords", "synthesizers/oscillators": "line",
    "synthesizers/subtractive/acid": "acid", "synthesizers/subtractive/poly-pad": "chords", "synthesizers/subtractive/string-machine": "chords",
    "synthesizers/subtractive/synth-brass": "stabs", "synthesizers/subtractive/on-demand": "comp", "synthesizers/subtractive": "line",
    "synthesizers/voice-and-formant/choir": "chords", "synthesizers/voice-and-formant": "line",
    "synthesizers/wavetable/chebyshev": "strike", "synthesizers/wavetable/vector": "chords", "synthesizers/wavetable/scanning": "slow", "synthesizers/wavetable": "comp",
};

/** The phrase of an instrument: { seconds, notes: [[time in s, note, length in s, velocity]] }. */
export function phraseOf(e, player) {
    const { beats, notes } = PHRASES[pick(PHRASE_OF, id(e))];
    const n0 = player.center;
    const inside = (n) => {
        while (hz(n) < player.low * 0.99 && n < 127) n += 12;
        while (hz(n) > player.high * 1.01 && n > 0) n -= 12;
        return n;
    };
    return { seconds: beats * 0.5, notes: notes.map(([t, i, d, v]) => [t * 0.5, player.pitched ? inside(n0 + i) : 60, d * 0.5, v]) };
}
