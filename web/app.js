// The demo page: the list of the programs, the player, the source.
// The programs are those of examples/, compiled by scripts/build_web.py.

import { SOUNDS, inputNames, inputsOf, monitorOf, phraseOf, placesOf, playerOf, tipOf } from "./demo.js";
import { draw } from "./controls.js";

const $ = (id) => document.getElementById(id);
const REPOSITORY = "https://github.com/sletz/faust-synthetic-data/blob/main/";
const RAW = "https://raw.githubusercontent.com/sletz/faust-synthetic-data/main/";
const FIRST = "synthesizers/subtractive/poly-pad";

const TABS = [["synthesizers", "Synthesizers"], ["physical-models", "Physical models"], ["effects", "Effects"], ["spatial", "Spatial"],
    ["generative", "Generative"], ["control", "Control"], ["analysis", "Analysis"], ["interfaces", "Interfaces"], ["utilities", "Utilities"]];
const SECTIONS = {
    "fm-and-pm": "FM and phase modulation", "additive-and-organ": "Additive and organ", "voice-and-formant": "Voice and formants",
    "winds-and-brass": "Winds and brass", "percussion-modal": "Percussion and modes", "mass-interaction": "Masses and springs",
    "amps-and-pedals": "Amps and pedals", "filters-and-eq": "Filters and EQ", "pitch-and-time": "Pitch and time", "lo-fi": "Lo-fi",
};
const sectionName = (s) => SECTIONS[s] || s[0].toUpperCase() + s.slice(1);

// GitHub Pages lets a browser keep a file for ten minutes without asking again:
// after an update the list, the programs and their descriptions would not match.
// "no-cache" asks each time whether the file has changed, and loads it only then.
const get = async (url, kind) => {
    const r = await fetch(url, { cache: "no-cache" });
    if (!r.ok) throw new Error(`${url}: ${r.status}`);
    return r[kind]();
};

const [catalog, levels] = await Promise.all([get("catalog.json", "json"), get("levels.json", "json")]);
for (const e of catalog) {
    e.id = e.path.replace(/^examples\/|\.dsp$/g, "");
    [e.tab, e.section] = e.category.split("/");
    e.words = `${e.name} ${e.description} ${e.tags.join(" ")} ${e.category} ${e.id}`.toLowerCase();
}
// a category added to the corpus gets its tab, after the others
for (const { tab } of catalog) if (!TABS.some(([t]) => t === tab)) TABS.push([tab, sectionName(tab.replaceAll("-", " "))]);
const byId = new Map(catalog.map((e) => [e.id, e]));

// ================================================================== the list

let current = null, tab = "", order = [];

const node = (tag, attributes = {}, ...children) => {
    const n = document.createElement(tag);
    for (const [k, v] of Object.entries(attributes)) if (v != null) n.setAttribute(k, v);
    n.append(...children);
    return n;
};

function showTabs() {
    $("count").textContent = `${catalog.length} programs. Press play, move the controls, read the source.`;
    $("tabs").replaceChildren(...TABS.map(([t, name]) => {
        const a = node("a", { href: `#${t}`, "data-tab": t }, `${name} `, node("small", {}, String(catalog.filter((e) => e.tab === t).length)));
        return a;
    }));
}

function showList() {
    const query = $("search").value.trim().toLowerCase().split(/\s+/).filter(Boolean);
    const found = catalog.filter((e) => query.length ? query.every((w) => e.words.includes(w)) : e.tab === tab);
    order = found;
    const groups = new Map();
    for (const e of found) {
        const key = query.length ? e.category : e.section || "";
        if (!groups.has(key)) groups.set(key, []);
        groups.get(key).push(e);
    }
    const title = (key) => key.split("/").map((s) => TABS.find(([t]) => t === s)?.[1] || sectionName(s)).join(", ");
    $("programs").replaceChildren(...[...groups].flatMap(([key, list]) => [
        ...(key ? [node("h3", { id: `s-${key.replace("/", "-")}` }, title(key))] : []),
        ...list.map((e) => node("a", { href: `#${e.id}`, "data-id": e.id }, node("b", {}, e.name), node("span", {}, e.description))),
    ]), ...(found.length ? [] : [node("p", {}, "No program matches. Try a function (fi.svf), a technique or an instrument.")]));
    $("chips").replaceChildren(...(query.length || groups.size < 2 ? [] : [...groups.keys()].map((key) => {
        const b = node("button", { type: "button" }, title(key));
        b.onclick = () => $(`s-${key}`).scrollIntoView({ block: "start", behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
        return b;
    })));
    mark();
}

function mark() {
    for (const a of document.querySelectorAll("#tabs a")) {
        if (a.dataset.tab === tab) { a.setAttribute("aria-current", "true"); $("tabs").scrollLeft = a.offsetLeft - ($("tabs").clientWidth - a.offsetWidth) / 2; } else a.removeAttribute("aria-current");
    }
    for (const a of document.querySelectorAll("#programs a")) {
        if (a.dataset.id === current?.id) a.setAttribute("aria-current", "true"); else a.removeAttribute("aria-current");
    }
}

/** Bring the current program into view, moving the list and not the page. */
function reveal() {
    const list = $("programs"), a = list.querySelector("a[aria-current]");
    if (!a || list.scrollHeight <= list.clientHeight) return;
    const y = a.getBoundingClientRect().top - list.getBoundingClientRect().top;
    if (y < 0 || y + a.offsetHeight > list.clientHeight) list.scrollTop += y - list.clientHeight / 3;
}

/** #effects shows a category, #effects/delays/tape-echo a program. */
function route() {
    const hash = decodeURIComponent(location.hash.slice(1));
    const e = byId.get(hash);
    const wide = matchMedia("(min-width: 861px)").matches;
    if (e) {
        if (tab !== e.tab) { tab = e.tab; if (!$("search").value) showList(); }
        document.body.classList.add("open");
        if (e !== current) open(e);
        mark();
        reveal();
        return;
    }
    const known = TABS.some(([t]) => t === hash);
    tab = known ? hash : TABS[0][0];
    $("search").value = "";
    document.body.classList.remove("open");
    showList();
    $("programs").scrollTop = 0;
    if (!current) open(known ? order[0] : byId.get(FIRST)); else if (wide && known && current.tab !== tab) open(order[0]);
    mark();
    reveal();
}

function step(k) {
    const list = order.includes(current) ? order : catalog.filter((e) => e.tab === current.tab);
    location.hash = list[(list.indexOf(current) + k + list.length) % list.length].id;
}

// =================================================================== the audio

let ctx, master, wave, spectrum, session = null, wanted = false, turn = 0, runtime, mixer;
const files = new Map();

async function engine() {
    if (!ctx) {
        ctx = new AudioContext({ latencyHint: "interactive" });
        master = new GainNode(ctx, { gain: volume() });
        // only there to catch what a slider pushed to its end may do
        const guard = new DynamicsCompressorNode(ctx, { threshold: -2, knee: 0, ratio: 20, attack: 0.002, release: 0.1 });
        wave = new AnalyserNode(ctx, { fftSize: 2048 });
        spectrum = new AnalyserNode(ctx, { fftSize: 4096, smoothingTimeConstant: 0.75, minDecibels: -96, maxDecibels: -18 });
        master.connect(guard).connect(ctx.destination);
        guard.connect(wave); guard.connect(spectrum);
    }
    // the browser may be waiting for a click: never block on it
    ctx.resume();
    runtime ??= import("./faustwasm/index.js");
    return runtime;
}
const volume = () => ($("volume").value / 100) ** 2 * 1.5;

const cached = (key, make) => {
    if (!files.has(key)) files.set(key, make().catch((err) => { files.delete(key); throw err; }));
    return files.get(key);
};
const description = (e, suffix = "") => cached(`${e.id}${suffix}.json`, () => get(`dsp/${e.id}${suffix}.json`, "json"));
const compile = (url) => cached(url, async () => WebAssembly.compile(await get(url, "arrayBuffer")));
const sound = (url) => cached(url, async () => ctx.decodeAudioData(await get(url, "arrayBuffer")));

async function factory(e, suffix = "") {
    const [json, module] = await Promise.all([description(e, suffix), compile(`dsp/${e.id}${suffix}.wasm`)]);
    const soundfiles = {};
    for (const item of json.ui.flatMap(function all(i) { return i.items ? i.items.flatMap(all) : [i]; })) {
        if (item.type !== "soundfile") continue;
        for (const name of item.url.slice(1, -1).split(";").map((n) => n.slice(1, -1))) {
            const b = await sound(`../examples/${e.category}/${name}`);
            soundfiles[name] = { sampleRate: b.sampleRate, audioBuffer: Array.from({ length: b.numberOfChannels }, (_, c) => b.getChannelData(c)) };
        }
    }
    return { module, json: JSON.stringify(json), soundfiles };
}

/** Everything that sounds for one program, from its inputs to the master. */
class Session {
    constructor(e) {
        this.e = e;
        this.out = new GainNode(ctx, { gain: 0 });
        this.out.connect(master);
        this.nodes = [];        // to disconnect
        this.sources = [];      // to stop
        this.feeds = [];        // the inputs of an effect
        this.meters = [];
    }

    async start() {
        const { e } = this;
        const trim = 10 ** ((levels[e.path] || 0) / 20);
        if (e.recording) {
            const s = new AudioBufferSourceNode(ctx, { buffer: await sound(e.recording), loop: true });
            s.connect(this.out); this.sources.push(s); s.start();
            return;
        }
        const { FaustMonoDspGenerator, FaustPolyDspGenerator } = await engine();
        if (e.voices) {
            mixer ??= compile("faustwasm/mixer64.wasm");
            const [voiceFactory, effectFactory, mixerModule] = await Promise.all([factory(e), e.effect ? factory(e, ".fx") : undefined, mixer]);
            this.node = await new FaustPolyDspGenerator().createNode(ctx, { voices: e.voices, name: e.id, voiceFactory, mixerModule, effectFactory });
        } else {
            this.node = await new FaustMonoDspGenerator().createNode(ctx, { name: e.id, factory: await factory(e) });
        }
        this.wet = new GainNode(ctx, { gain: trim });
        this.wet.connect(this.out);
        this.dry = new GainNode(ctx, { gain: 0 });
        this.dry.connect(this.out);
        this.outputs();
        if (e.inputs) this.inputs();
        this.node.setOutputParamHandler((path, v) => { if (session === this) controls[path]?.set(v); });
        for (const [address, v] of settings) this.node.setParamValue(address, v);
        this.player = playerOf(e, ui, this.node, (address, v) => { settings.set(address, v); controls[address]?.set(v); });
    }

    outputs() {
        const { e, node } = this, n = e.outputs, monitor = monitorOf(e);
        const split = new ChannelSplitterNode(ctx, { numberOfOutputs: n });
        node.connect(split);
        this.nodes.push(split);
        if (monitor) this.monitor(monitor.kind, split, n);
        else if (n <= 2) node.connect(this.wet);
        else placesOf(e).forEach((x, k) => {
            const pan = new StereoPannerNode(ctx, { pan: x, channelCount: 1, channelCountMode: "explicit" });
            split.connect(pan, k); pan.connect(this.wet);
            this.nodes.push(pan);
        });
        if (n > 2) for (let k = 0; k < n; k++) {
            const a = new AnalyserNode(ctx, { fftSize: 1024 });
            split.connect(a, k);
            this.meters.push(a); this.nodes.push(a);
        }
    }

    /** The control signals of a program, made audible. */
    monitor(kind, split, n) {
        const tone = (frequency, type, gain) => {
            const o = new OscillatorNode(ctx, { frequency, type }), g = new GainNode(ctx, { gain });
            o.connect(g).connect(this.wet); o.start();
            this.sources.push(o); this.nodes.push(g);
            return [o, g];
        };
        if (kind === "level") {
            const [, g] = tone(220, "triangle", 0);
            const depth = new GainNode(ctx, { gain: 0.3 });
            split.connect(depth, 0); depth.connect(g.gain); this.nodes.push(depth);
        } else if (kind === "pitch") {
            [220, 330, 440, 660].slice(0, n).forEach((f, k) => {
                const [o] = tone(f, "sine", 0.09), depth = new GainNode(ctx, { gain: 500 });
                split.connect(depth, k); depth.connect(o.detune); this.nodes.push(depth);
            });
        } else {
            split.connect(this.wet, 0);
            const [, g] = tone(1500, "square", 0), depth = new GainNode(ctx, { gain: 0.12 });
            split.connect(depth, 1); depth.connect(g.gain); this.nodes.push(depth);
        }
    }

    inputs() {
        const { e } = this, count = inputsOf(e).length;
        const merge = new ChannelMergerNode(ctx, { numberOfInputs: e.inputs });
        merge.connect(this.node);
        this.nodes.push(merge);
        for (let f = 0; f < count; f++) {
            // each sound goes to one input, to a pair, or to all of them
            const ports = count === 1 ? [...Array(e.inputs).keys()] : e.inputs === 2 * count ? [2 * f, 2 * f + 1] : [f];
            const into = new GainNode(ctx, { channelCount: ports.length === 1 ? 1 : 2, channelCountMode: "explicit" });
            const split = new ChannelSplitterNode(ctx, { numberOfOutputs: 2 });
            into.connect(split); into.connect(this.dry);
            ports.forEach((p, k) => split.connect(merge, ports.length === 1 ? 0 : k % 2, p));
            this.nodes.push(into, split);
            this.feeds.push({ into, source: null });
        }
    }

    /** Give a sound to input f; all of them start again together, to stay in time. */
    async feed(choice) {
        const buffers = await Promise.all(choice.map((c) => c === "mic" ? microphone() : c === "none" ? null : c instanceof AudioBuffer ? c : sound(`sounds/${c}.flac`)));
        if (this.over) return;
        const at = ctx.currentTime + 0.03;
        this.feeds.forEach((f, k) => {
            f.source?.disconnect();
            f.source?.stop?.();
            f.source = null;
            const b = buffers[k];
            if (!b) return;
            if (b instanceof MediaStream) f.source = new MediaStreamAudioSourceNode(ctx, { mediaStream: b });
            else { f.source = new AudioBufferSourceNode(ctx, { buffer: b, loop: true }); f.source.start(at); }
            f.source.connect(f.into);
        });
    }

    bypass(on) {
        this.wet?.gain.setTargetAtTime(on ? 0 : 10 ** ((levels[this.e.path] || 0) / 20), ctx.currentTime, 0.01);
        this.dry?.gain.setTargetAtTime(on ? 0.8 / Math.sqrt(this.feeds.length || 1) : 0, ctx.currentTime, 0.01);
    }

    fade(to, seconds) { this.out.gain.setTargetAtTime(to, ctx.currentTime, seconds / 3); }

    stop() {
        this.over = true;
        this.fade(0, 0.06);
        setTimeout(() => {
            for (const s of [...this.sources, ...this.feeds.map((f) => f.source)]) { s?.stop?.(); s?.disconnect(); }
            this.node?.stopSensors?.();
            this.node?.disconnect(); this.node?.destroy?.();
            for (const n of [...this.nodes, this.wet, this.dry, this.out]) n?.disconnect();
        }, 160);
    }
}

let stream;
async function microphone() {
    stream ??= await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
    return stream;
}
function closeMicrophone() { stream?.getTracks().forEach((t) => t.stop()); stream = null; }

// ================================================================== the player

let ui = [], controls = {}, settings = new Map(), choice = [];

function say(text) { $("status").textContent = text; }

async function open(e) {
    const mine = ++turn;
    current = e;
    letGo();
    halt();
    settings = new Map();
    document.title = `${e.name}, Faust examples`;
    $("player").hidden = false;
    $("where").textContent = [TABS.find(([t]) => t === e.tab)[1], e.section && sectionName(e.section)].filter(Boolean).join(", ");
    $("name").textContent = e.name;
    $("description").textContent = `${e.description}.`;
    say(e.recording ? "This program calls functions of the C library, which a browser cannot do: play gives a recording of it, its modulation index going up and down."
        : tipOf(e) || monitorOf(e)?.note || "");
    $("back").href = `#${e.tab}`;
    $("bypass-box").hidden = !e.inputs || !!monitorOf(e);
    $("bypass").checked = false;
    $("facts").textContent = [`${e.inputs} in, ${e.outputs} out`, e.voices > 1 && `${e.voices} voices`, `${e.license} license`,
        e.compiler && "compiled with faust-rs, for its ondemand primitive"].filter(Boolean).join(", ");
    $("github").href = REPOSITORY + e.path;
    $("ide").href = `https://faustide.grame.fr/?autorun=1&voices=${e.voices || 0}&name=${e.id.split("/").pop()}&code=${encodeURIComponent(RAW + e.path)}`;
    $("ide").hidden = !!(e.compiler || e.recording);
    $("panel").hidden = !!e.recording;
    $("keys").hidden = true;
    $("tooltip").textContent = "";
    choice = inputsOf(e).slice();
    showInputs();
    speakers(e);
    $("code").textContent = "";
    get(`../${e.path}`, "text").then((t) => { if (current === e) $("code").innerHTML = highlight(t); }, () => { if (current === e) $("code").textContent = "The source did not load."; });
    if (e.recording) { ui = []; if (wanted) play(); return; }
    try {
        const json = await description(e), fx = e.effect ? await description(e, ".fx") : null;
        if (mine !== turn) return;
        ui = [...json.ui, ...(fx ? fx.ui.map((g) => ({ ...g, title: "Effect, shared by the voices" })) : [])];
    } catch (err) {
        if (mine === turn) say(`This program did not load (${err.message}).`);
        return;
    }
    controls = draw($("controls"), ui, {
        hidden: (i, meta) => meta.hidden === "1" || (e.voices && /^(freq|gain|gate)$/.test(i.label)),
        change(address, v) { settings.set(address, v); session?.node?.setParamValue(address, v); },
        tell(t) { $("tooltip").textContent = t; },
    });
    if (!Object.keys(controls).length) $("controls").replaceChildren(node("p", {}, "This program has no control of its own."));
    const all = ui.flatMap(function every(i) { return i.items ? i.items.flatMap(every) : [i]; });
    $("sensors").hidden = !(all.some((i) => (i.meta || []).some((m) => m.acc || m.gyr)) && navigator.maxTouchPoints > 0 && "DeviceMotionEvent" in window);
    const silent = playerOf(e, ui, { setParamValue() { }, keyOn() { }, keyOff() { } });
    $("phrase-box").hidden = !silent;
    $("phrase").checked = true;
    if (silent?.pitched) { $("keys").hidden = false; keyboard(silent); }
    if (wanted) play();
}

async function play() {
    wanted = true;
    const mine = ++turn, e = current;
    halt();
    $("play").classList.add("playing", "loading");
    $("play").setAttribute("aria-label", "Stop");
    const s = new Session((await engine(), e));
    try {
        await s.start();
        if (mine !== turn) return s.stop();
        session = s;
        if (s.feeds.length) await s.feed(choice);
        if (mine !== turn) return;
        s.bypass($("bypass").checked);
        s.fade(1, 0.03);
        if (s.player && $("phrase").checked) startPhrase();
        if (ctx.state === "suspended") say("The browser is waiting for a click to let the sound out.");
        requestAnimationFrame(frame);
    } catch (err) {
        console.error(err);
        s.stop();
        if (session === s) session = null;
        if (mine === turn) { say(`This program did not start (${err.message}).`); wanted = false; idle(); }
    } finally {
        if (mine === turn) $("play").classList.remove("loading");
    }
}

function halt() {
    stopPhrase();
    session?.stop();
    session = null;
}
function idle() { $("play").classList.remove("playing", "loading"); $("play").setAttribute("aria-label", "Play"); }
function stop() { wanted = false; turn++; letGo(); halt(); idle(); closeMicrophone(); }

// --------------------------------------------------- the sounds of an effect

function showInputs() {
    const box = $("inputs"), names = current.inputs ? inputNames(current) : [];
    box.hidden = !names.length;
    const all = [...Object.entries(SOUNDS), ["mic", "Microphone"], ["file", "A file…"]];
    const give = async (k, value) => {
        const before = choice[k];
        if (value === "file") {
            const file = await pickFile();
            if (!file) return showInputs();
            await engine();
            try { value = await ctx.decodeAudioData(await file.arrayBuffer()); value.title = file.name; } catch { say(`${file.name} is not a sound this browser can read.`); return showInputs(); }
        }
        choice[k] = value;
        showInputs();
        if (value === "mic") say("The microphone is open: use headphones, or the loudspeakers will feed back.");
        else if (before === "mic" && !choice.includes("mic")) closeMicrophone();
        try { await session?.feed(choice); } catch { choice[k] = before; showInputs(); say("The microphone is not available."); }
    };
    const title = (v) => v instanceof AudioBuffer ? v.title : null;
    box.replaceChildren(node("div", { class: "bar" }, node("h3", {}, names.length > 1 ? "Sounds in" : "Sound in"),
        node("span", { class: "hint" }, "Loops played by other programs of this page. A file of yours stays on your computer.")),
    node("div", { class: names.length > 1 ? "feeds" : "" }, ...names.map((name, k) => {
        const row = node("div", { class: "feed" });
        if (names.length > 1) {
            const select = node("select", { id: `feed${k}` }, ...[...all, ["none", "Nothing"]].map(([v, t]) => node("option", { value: v }, t)));
            if (title(choice[k])) select.append(node("option", { value: "own" }, title(choice[k])));
            select.value = title(choice[k]) ? "own" : choice[k];
            select.onchange = () => give(k, select.value);
            row.append(node("label", { for: `feed${k}` }, name), select);
        } else {
            row.append(...all.map(([v, t]) => {
                const b = node("button", { type: "button", class: "pill", "aria-pressed": String(v === choice[k] || (v === "file" && !!title(choice[k]))) }, v === "file" && title(choice[k]) || t);
                b.onclick = () => give(k, v);
                return b;
            }));
        }
        return row;
    })));
}

function pickFile() {
    return new Promise((done) => {
        const input = node("input", { type: "file", accept: "audio/*" });
        input.onchange = () => done(input.files[0]);
        input.oncancel = () => done(null);
        input.click();
    });
}

// ----------------------------------------------------------------- the phrase

let phrase = null, ticker = null;

function startPhrase() {
    const p = phraseOf(current, session.player);
    // a note that lasts beyond the end of the phrase ends in the next turn
    const events = p.notes.flatMap(([t, n, d, v]) => [[t, 1, n, v], [(t + d) % p.seconds, 0, n]]).sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    phrase = { events, seconds: p.seconds, t0: ctx.currentTime + 0.08, k: 0, sounding: new Set() };
    // a worker keeps the time when the page is in the background
    ticker ??= new Worker(URL.createObjectURL(new Blob(["setInterval(() => postMessage(0), 10)"], { type: "text/javascript" })));
    ticker.onmessage = tick;
}
function tick() {
    if (!phrase || !session?.player) return;
    const late = ctx.currentTime - phrase.t0 - phrase.seconds;
    if (late > 2) phrase.t0 += Math.floor(late / phrase.seconds) * phrase.seconds;
    for (;;) {
        const [t, on, n, v] = phrase.events[phrase.k];
        if (phrase.t0 + t > ctx.currentTime + 0.005) break;
        if (on) { session.player.on(n, v); phrase.sounding.add(n); } else if (phrase.sounding.delete(n)) session.player.off(n);
        lit(n, on);
        if (++phrase.k === phrase.events.length) { phrase.k = 0; phrase.t0 += phrase.seconds; }
    }
}
function stopPhrase() {
    if (phrase && session?.player) for (const n of phrase.sounding) { session.player.off(n); lit(n, 0); }
    phrase = null;
    for (const k of document.querySelectorAll("#keyboard .down")) k.classList.remove("down");
}

// --------------------------------------------------------------- the keyboard

const BLACK = [1, 3, 6, 8, 10];
const ROW = ["KeyA", "KeyW", "KeyS", "KeyE", "KeyD", "KeyF", "KeyT", "KeyG", "KeyY", "KeyH", "KeyU", "KeyJ", "KeyK", "KeyO", "KeyL", "KeyP", "Semicolon"];
const held = new Map(), since = new Map();
const SHORTEST = 100;       // ms: a program reads its gate once per block, and a tap must not fall between two
let lowest = 48, range = null, starting = null;
const letGo = () => { held.clear(); since.clear(); };

const inRange = (n) => { const f = 440 * 2 ** ((n - 69) / 12); return !range || (f >= range.low * 0.97 && f <= range.high * 1.03); };
const lit = (n, on) => document.querySelector(`#keyboard [data-n="${n}"]`)?.classList.toggle("down", !!on);

function keyboard(player) {
    if (player) { range = player; lowest = Math.max(12, 12 * Math.floor((player.center - 8) / 12)); }
    const octaves = $("player").clientWidth < 560 ? 2 : 3, whites = 7 * octaves + 1, width = 100 / whites;
    const keys = [];
    let w = 0;
    for (let n = lowest; n <= lowest + 12 * octaves; n++) {
        const black = BLACK.includes(n % 12);
        const k = node("div", { "data-n": n, class: `${black ? "black" : ""} ${inRange(n) ? "" : "off"}`.trim() });
        k.style.left = `${black ? w * width - width * 0.3 : w * width}%`;
        k.style.width = `${black ? width * 0.6 : width}%`;
        if (n % 12 === 0) k.append(node("span", {}, `C${n / 12 - 1}`));
        if (!black) w++;
        keys.push(k);
    }
    $("keyboard").replaceChildren(...keys);
}

async function press(key, n, v = 100) {
    if (!inRange(n)) return;
    release(key);
    held.set(key, n);
    lit(n, 1);
    if (!session) {
        $("phrase").checked = false;
        starting ??= play().finally(() => { starting = null; });
        await starting;
    }
    if (phrase) { stopPhrase(); $("phrase").checked = false; lit(n, 1); }
    // the key may have been left while the program was starting: play it all the same
    session?.player?.on(n, v);
    since.set(n, performance.now());
    if (held.get(key) !== n) leave(n);
}
function release(key) {
    if (!held.has(key)) return;
    const n = held.get(key);
    held.delete(key);
    leave(n);
}
function leave(n) {
    const player = session?.player, at = since.get(n);
    if (at === undefined || [...held.values()].includes(n)) return;
    setTimeout(() => {
        if (since.get(n) !== at || [...held.values()].includes(n)) return;
        since.delete(n);
        player?.off(n);
        lit(n, 0);
    }, Math.max(0, at + SHORTEST - performance.now()));
}

const under = (ev) => document.elementFromPoint(ev.clientX, ev.clientY)?.closest("#keyboard [data-n]");
$("keyboard").onpointerdown = (ev) => {
    const k = under(ev);
    if (!k) return;
    ev.preventDefault();
    $("keyboard").setPointerCapture(ev.pointerId);
    const box = k.getBoundingClientRect();
    press(ev.pointerId, +k.dataset.n, Math.round(60 + 60 * (ev.clientY - box.top) / box.height));
};
$("keyboard").onpointermove = (ev) => {
    if (!held.has(ev.pointerId)) return;
    const n = +(under(ev)?.dataset.n ?? NaN);
    if (n && n !== held.get(ev.pointerId)) press(ev.pointerId, n);
};
$("keyboard").onpointerup = $("keyboard").onpointercancel = (ev) => release(ev.pointerId);
$("lower").onclick = () => { lowest = Math.max(0, lowest - 12); keyboard(); };
$("higher").onclick = () => { lowest = Math.min(84, lowest + 12); keyboard(); };

const typing = (t) => t.closest?.("input:not([type=range]):not([type=checkbox]), select, textarea");
addEventListener("keydown", (ev) => {
    if (ev.metaKey || ev.ctrlKey || ev.altKey || typing(ev.target)) return;
    const k = ROW.indexOf(ev.code);
    if (k >= 0 && !$("keys").hidden) { ev.preventDefault(); if (!ev.repeat) press(ev.code, lowest + 12 + k); }
    else if (ev.code === "Space" && !ev.target.closest?.("button, a, input, [role=slider]")) { ev.preventDefault(); if (!ev.repeat) $("play").click(); }
});
addEventListener("keyup", (ev) => release(ev.code));
addEventListener("blur", () => { for (const k of [...held.keys()]) release(k); });

$("midi").onclick = async () => {
    try {
        const access = await navigator.requestMIDIAccess();
        const listen = () => {
            const names = [];
            for (const input of access.inputs.values()) {
                names.push(input.name);
                input.onmidimessage = ({ data }) => {
                    const [status, n, v] = data, kind = status >> 4;
                    if (kind === 9 && v > 0) press(`midi${n}`, n, v); else if (kind === 8 || kind === 9) release(`midi${n}`);
                    else if (kind < 15) session?.node?.midiMessage(data);
                };
            }
            say(names.length ? `Listening to ${names.join(", ")}.` : "No MIDI keyboard found: plug one in.");
        };
        access.onstatechange = listen;
        listen();
    } catch { say("This browser gives no access to MIDI."); }
};

// ============================================================ what is drawn

const colour = "#ff9a5c";
let speakerDots = [];

function speakers(e) {
    const box = $("speakers"), n = e.outputs;
    box.toggleAttribute("hidden", n <= 2);
    speakerDots = [];
    if (n <= 2) return;
    const places = placesOf(e), ringed = /square-decoder|ring/.test(e.id);
    const NS = "http://www.w3.org/2000/svg";
    const dot = (x, y, r, fill) => { const c = document.createElementNS(NS, "circle"); for (const [k, v] of Object.entries({ cx: x, cy: y, r, fill })) c.setAttribute(k, v); return c; };
    const all = [];
    if (ringed) all.push(dot(0, 0, 0.12, "#ffffff66"));
    for (let k = 0; k < n; k++) {
        const a = (n === 4 ? [-45, 45, 135, -135][k] : -k * 360 / n) * Math.PI / 180;
        const [x, y] = ringed ? [Math.sin(a), -Math.cos(a)] : [n === 8 ? places[k] : 2 * k / (n - 1) - 1, 0];
        const r = ringed || n === 4 ? 0.2 : 0.12;
        const level = dot(x, y, 0, "var(--orange)");
        all.push(dot(x, y, r, "#ffffff26"), level);
        speakerDots.push([level, r]);
    }
    box.replaceChildren(...all);
}

const canvas = $("scope"), pen = canvas.getContext("2d");
const time = new Float32Array(2048), bins = new Uint8Array(2048), part = new Float32Array(1024);

function paint() {
    const ratio = Math.min(2, devicePixelRatio || 1), W = canvas.clientWidth, H = canvas.clientHeight;
    if (!W) return;
    if (canvas.width !== Math.round(W * ratio) || canvas.height !== Math.round(H * ratio)) { canvas.width = Math.round(W * ratio); canvas.height = Math.round(H * ratio); }
    pen.setTransform(ratio, 0, 0, ratio, 0, 0);
    pen.clearRect(0, 0, W, H);
    // the spectrum, from 30 Hz to 18 kHz, fills the ground
    const live = session && ctx;
    if (live) spectrum.getByteFrequencyData(bins); else bins.fill(0);
    pen.beginPath();
    pen.moveTo(0, H);
    const hz = live ? ctx.sampleRate / spectrum.fftSize : 12;
    for (let x = 0; x <= W; x += 2) {
        const a = 30 * 600 ** (x / W) / hz, b = 30 * 600 ** ((x + 2) / W) / hz;
        let v = 0;
        if (b - a < 1) { const i = Math.floor(a), f = a - i; v = bins[i] * (1 - f) + bins[i + 1] * f; } else for (let i = Math.floor(a); i <= b; i++) v = Math.max(v, bins[i]);
        pen.lineTo(x, H - v / 255 * H);
    }
    pen.lineTo(W, H);
    pen.fillStyle = "#7d7fe055";
    pen.fill();
    // the waveform, held by its first rising zero
    pen.beginPath();
    if (live) {
        wave.getFloatTimeDomainData(time);
        let s = 0;
        while (s < 1023 && !(time[s] <= 0 && time[s + 1] > 0)) s++;
        if (s === 1023) s = 0;
        for (let i = 0; i < 1024; i++) pen.lineTo(i / 1023 * W, H / 2 - Math.max(-1, Math.min(1, time[s + i] * 1.6)) * (H / 2 - 3));
    } else for (let x = 0; x <= W; x += 2) {        // at rest, a drawing: three partials under a window
        const t = x / W, w = Math.sin(Math.PI * t) ** 2;
        pen.lineTo(x, H / 2 - w * H * 0.42 * (0.6 * Math.sin(40 * t) + 0.28 * Math.sin(80 * t + 1) + 0.2 * Math.sin(200 * t)));
    }
    pen.strokeStyle = live ? colour : "#ffffff4d";
    pen.lineWidth = 2;
    pen.lineJoin = "round";
    pen.stroke();
}

function frame() {
    paint();
    if (!session) { for (const [dot] of speakerDots) dot.setAttribute("r", 0); return; }
    session.meters.forEach((a, k) => {
        a.getFloatTimeDomainData(part);
        let top = 0;
        for (const x of part) top = Math.max(top, Math.abs(x));
        const [dot, r] = speakerDots[k] || [];
        dot?.setAttribute("r", (r * Math.sqrt(Math.min(1, top * 2))).toFixed(3));
    });
    requestAnimationFrame(frame);
}
new ResizeObserver(() => { paint(); if (!$("keys").hidden) keyboard(); }).observe(canvas);

/** Colours for Faust: comments, strings, numbers, library functions, words of the language. */
function highlight(text) {
    const safe = (t) => t.replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" })[c]);
    const rule = /(\/\/[^\n]*|\/\*[\s\S]*?\*\/)|("(?:[^"\\]|\\.)*")|\b([a-z]{2}\.[A-Za-z_]\w*)|\b(import|declare|process|effect|with|letrec|where|environment|library|component|case|par|seq|sum|prod|button|checkbox|hslider|vslider|nentry|hbargraph|vbargraph|hgroup|vgroup|tgroup|attach|select2|select3|rdtable|rwtable|waveform|soundfile|ondemand|route|ffunction|fconstant|fvariable)\b|((?<![\w.])\d+\.?\d*(?:e-?\d+)?)/g;
    let out = "", at = 0;
    for (const m of text.matchAll(rule)) {
        const k = m.slice(1).findIndex((g) => g !== undefined);
        out += `${safe(text.slice(at, m.index))}<span class="k-${"cslwn"[k]}">${safe(m[0])}</span>`;
        at = m.index + m[0].length;
    }
    return out + safe(text.slice(at));
}

// ==================================================================== events

const fill = () => $("volume").style.setProperty("--p", `${$("volume").value}%`);
$("volume").oninput = () => { fill(); master?.gain.setTargetAtTime(volume(), ctx.currentTime, 0.015); };
$("play").onclick = () => wanted ? stop() : play();
$("previous").onclick = () => step(-1);
$("next").onclick = () => step(1);
$("phrase").onchange = () => { if ($("phrase").checked && session?.player) startPhrase(); else stopPhrase(); };
$("bypass").onchange = () => session?.bypass($("bypass").checked);
$("reset").onclick = () => {
    for (const [address, c] of Object.entries(controls)) if (c.input) { c.set(c.init); if (settings.has(address)) session?.node?.setParamValue(address, c.init); }
    settings.clear();
};
$("copy").onclick = async () => {
    await navigator.clipboard.writeText($("code").textContent);
    $("copy").textContent = "Copied";
    setTimeout(() => { $("copy").textContent = "Copy"; }, 1500);
};
$("sensors").onclick = async () => {
    for (const kind of [window.DeviceMotionEvent, window.DeviceOrientationEvent]) await kind?.requestPermission?.().catch(() => { });
    if (!session) await play();
    session?.node?.startSensors();
    say("The motion sensors are on: tilt the phone.");
};
$("search").oninput = () => { if ($("search").value) document.body.classList.remove("open"); showList(); };
$("programs").onclick = (ev) => { if (ev.target.closest("a") && matchMedia("(max-width: 860px)").matches) scrollTo(0, 0); };
addEventListener("hashchange", route);

fill();
showTabs();
route();
paint();
