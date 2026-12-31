#!/usr/bin/env node
// Check the WebAssembly programs of the demo page against faustprobe.
//
// Renders one second of every program of web/catalog.json as the page does
// (web/faustwasm, blocks of 128 frames) and with `faustprobe --double` from
// its source: same input, same note, controls at their defaults. The two
// must agree within -60 dB of the peak, or be close in level for a program
// whose sound depends on the last bits (chaos, feedback), which is listed.
// faustprobe loads no sound file: a program that reads one must be audible.
//
// With --demo, renders instead what the page plays with each program (the
// first 8 s of web/demo.js: its test sounds, its phrases), and writes in
// web/levels.json the gain that brings it to -20 LUFS: the programs are not
// equally loud, and a visitor goes from one to the next. A demonstration that
// is silent or not finite fails; one that goes above full scale is listed, and
// turned down in the page. Needs flac.
//
// Usage: scripts/check_web.mjs [--demo] [WORD...]   only the paths that hold a WORD
// Exit status: 0 when every program passes, 1 otherwise.

import { execFile, execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { cpus, tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { promisify } from "node:util";

const ROOT = dirname(dirname(fileURLToPath(import.meta.url)));
const WEB = join(ROOT, "web");
const { FaustMonoDspGenerator, FaustPolyDspGenerator } =
    await import(pathToFileURL(join(WEB, "faustwasm/index.js")));
const { SOUNDS, inputsOf, items, monitorOf, phraseOf, placesOf, playerOf } =
    await import(pathToFileURL(join(WEB, "demo.js")));
const run = promisify(execFile);
const SR = 48000, N = SR, BLOCK = 128, OFF = 281 * BLOCK;
const tmp = mkdtempSync(join(tmpdir(), "check-web-"));

// the input: a decaying 220 Hz tone struck every quarter of a second, and noise
let seed = 1;
const input = Float32Array.from({ length: N }, (_, i) => {
    seed = (Math.imul(seed, 1103515245) + 12345) >>> 0;
    const t = (i % 12000) / SR;
    return 0.4 * Math.sin(2 * Math.PI * 220 * i / SR) * Math.exp(-8 * t) + 0.05 * (seed / 2 ** 31 - 1);
});
writeFileSync(join(tmp, "in.f32"), Buffer.from(input.buffer));

// a 16-bit mono .wav with the usual header, the only kind of the corpus
const wav = (path) => {
    const raw = readFileSync(path);
    const data = new Int16Array(raw.buffer.slice(raw.byteOffset + 44, raw.byteOffset + raw.length));
    return { sampleRate: raw.readUInt32LE(24), audioBuffer: [Float32Array.from(data, (x) => x / 32768)] };
};
const factory = (base, folder) => {
    const json = readFileSync(base + ".json", "utf8");
    const names = items(JSON.parse(json).ui).filter((i) => i.type === "soundfile")
        .flatMap((i) => i.url.slice(1, -1).split(";").map((n) => n.slice(1, -1)));
    return {
        module: new WebAssembly.Module(readFileSync(base + ".wasm")), json,
        soundfiles: Object.fromEntries(names.map((n) => [n, wav(join(folder, n))])),
    };
};
const mixer = new WebAssembly.Module(readFileSync(join(WEB, "faustwasm/mixer64.wasm")));

async function page(e) {
    const base = join(WEB, "dsp", relative("examples", e.path).replace(/\.dsp$/, ""));
    const folder = dirname(join(ROOT, e.path));
    const voice = factory(base, folder);
    let dsp;
    const gates = items(JSON.parse(voice.json).ui)
        .filter((i) => /^(button|checkbox)$/.test(i.type) && i.label.toLowerCase() === "gate");
    if (e.voices) {
        dsp = await new FaustPolyDspGenerator().createOfflineProcessor(SR, BLOCK, 4, voice, mixer,
            e.effect ? factory(base + ".fx", folder) : null);
    } else {
        dsp = await new FaustMonoDspGenerator().createOfflineProcessor(SR, BLOCK, voice);
        if (gates.length === 1) dsp.setParamValue(gates[0].address, 1);
    }
    const outs = Array.from({ length: dsp.getNumOutputs() }, () => new Float32Array(N));
    const ins = dsp.getNumInputs();
    dsp.start();
    for (let k = 0; k < N; k += BLOCK) {
        if (e.voices && k === 0) dsp.keyOn(0, 60, 100);
        if (e.voices && k === OFF) dsp.keyOff(0, 60, 0);
        dsp.compute(Array.from({ length: ins }, () => input.subarray(k, k + BLOCK)),
            outs.map((o) => o.subarray(k, k + BLOCK)));
    }
    return { outs, gate: !e.voices && gates.length === 1 ? gates[0].address : null, files: Object.keys(voice.soundfiles).length };
}

async function reference(e, gate, id) {
    const out = join(tmp, `${id}.npy`);
    const args = ["--double", "--quiet", "--sr", SR, "-n", N, "--block", BLOCK,
        "--in", e.inputs ? "file:" + join(tmp, "in.f32") : "zero", "--out", out];
    if (e.voices) args.push("--nvoices", 4, "--note", `60:100@0..${OFF}`);
    if (gate) args.push("--set", gate + "=1");
    await run("faustprobe", [...args.map(String), join(ROOT, e.path)], { cwd: dirname(join(ROOT, e.path)), maxBuffer: 1 << 26 });
    const raw = readFileSync(out);
    rmSync(out);
    const start = raw.indexOf("\n") + 1;     // the end of the header of a .npy
    if (!raw.subarray(0, start).includes("<f8")) throw new Error("unexpected .npy type");
    return new Float64Array(raw.buffer.slice(raw.byteOffset + start, raw.byteOffset + raw.length));
}

const db = (x) => (20 * Math.log10(Math.max(x, 1e-15))).toFixed(1);
async function check(e, id) {
    const { outs, gate, files } = await page(e);
    if (files) {
        const top = Math.max(...outs.map((o) => o.reduce((m, x) => Math.max(m, Math.abs(x)), 0)));
        return top > 0.01 && top < 4 ? "" : `FAIL peak ${top} with its sound file`;
    }
    const ref = await reference(e, gate, id);
    const C = ref.length / N;
    if (C !== outs.length) return `FAIL ${C} outputs in faustprobe, ${outs.length} in the page`;
    let diff = 0, peak = 0, a = 0, b = 0;
    for (let i = 0; i < N; i++) for (let c = 0; c < C; c++) {
        const x = outs[c][i], y = ref[i * C + c];
        if (!Number.isFinite(x)) return `FAIL not finite at frame ${i}`;
        diff = Math.max(diff, Math.abs(x - y)); peak = Math.max(peak, Math.abs(y));
        a += x * x; b += y * y;
    }
    if (peak < 1e-5 && Math.sqrt(a / N) < 1e-5) return "silent with the default controls, in both";
    if (diff <= 1e-3 * peak) return "";
    const level = 10 * Math.log10(a / b);
    const text = `differs by ${db(diff / peak)} dB of the peak, ${level.toFixed(2)} dB in level`;
    return Math.abs(level) < 1.5 ? text : "FAIL " + text;
}

// ---------------------------------------------------------------- --demo

const T = 8 * SR;
const sounds = {};
function sound(name) {                      // [left, right] at the rate of the check
    return sounds[name] ??= (() => {
        const file = join(WEB, "sounds", name + ".flac");
        const raw = execFileSync("flac", ["-d", "-s", "-c", "--force-raw-format", "--endian=little", "--sign=signed", file], { maxBuffer: 1 << 26 });
        const pcm = new Int16Array(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length));
        const c = Math.round(pcm.length / (8 * 44100)), n = pcm.length / c;
        return [0, c - 1].map((ch) => Float32Array.from({ length: T }, (_, i) => {
            const x = i * 44100 / SR, k = Math.floor(x), f = x - k;
            return ((1 - f) * pcm[(k % n) * c + ch] + f * pcm[((k + 1) % n) * c + ch]) / 32768;
        }));
    })();
}

/** Integrated loudness (BS.1770, gated) of [left, right] at 48 kHz. */
function lufs(channels) {
    const biquad = (x, [b0, b1, b2, a1, a2]) => {
        let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
        return x.map((v) => { const y = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = v; y2 = y1; y1 = y; return y; });
    };
    const k = channels.map((c) => biquad(biquad(Float64Array.from(c),
        [1.53512485958697, -2.69169618940638, 1.19839281085285, -1.69065929318241, 0.73248077421585]),
        [1, -2, 1, -1.99004745483398, 0.99007225036621]));
    const blocks = [];
    for (let i = 0; i + 19200 <= T; i += 4800) {
        let sum = 0;
        for (const c of k) for (let j = i; j < i + 19200; j++) sum += c[j] * c[j];
        blocks.push(sum / 19200);
    }
    const mean = (l) => l.reduce((a, b) => a + b, 0) / l.length;
    const loud = blocks.filter((b) => b > 10 ** (-6.9309));
    return loud.length ? -0.691 + 10 * Math.log10(mean(loud.filter((b) => b > mean(loud) / 10))) : -Infinity;
}

async function demo(e) {
    const base = join(WEB, "dsp", relative("examples", e.path).replace(/\.dsp$/, ""));
    const folder = dirname(join(ROOT, e.path));
    const voice = factory(base, folder);
    const dsp = e.voices
        ? await new FaustPolyDspGenerator().createOfflineProcessor(SR, BLOCK, e.voices, voice, mixer, e.effect ? factory(base + ".fx", folder) : null)
        : await new FaustMonoDspGenerator().createOfflineProcessor(SR, BLOCK, voice);
    dsp.offline = true;
    const ins = dsp.getNumInputs(), from = inputsOf(e).map(sound);
    // one sound: left and right in turn; several: a pair for each, or an input for each
    const feed = Array.from({ length: ins }, (_, i) => from.length === 1 ? from[0][ins === 1 ? 0 : i % 2]
        : from.length * 2 === ins ? from[i >> 1][i % 2] : from[i][0]);
    const player = playerOf(e, JSON.parse(voice.json).ui, dsp);
    const events = [];
    if (player) {
        const { seconds, notes } = phraseOf(e, player);
        for (let t0 = 0; t0 < 8; t0 += seconds) for (const [t, n, d, v] of notes) {
            events.push([t0 + t + d, 0, () => player.off(n)], [t0 + t, 1, () => player.on(n, v)]);
        }
        events.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    }
    const outs = Array.from({ length: dsp.getNumOutputs() }, () => new Float32Array(T));
    dsp.start();
    for (let k = 0; k < T; k += BLOCK) {
        while (events.length && events[0][0] * SR < k + BLOCK) events.shift()[2]();
        dsp.compute(feed.map((f) => f.subarray(k, k + BLOCK)), outs.map((o) => o.subarray(k, k + BLOCK)));
    }
    if (monitorOf(e)) return { gain: 0 };
    const places = placesOf(e), stereo = [new Float32Array(T), new Float32Array(T)];
    let peak = 0;
    outs.forEach((o, c) => {
        const a = (places[c] + 1) * Math.PI / 4;
        const [l, r] = outs.length === 1 ? [1, 1] : outs.length === 2 ? [1 - c, c] : [Math.cos(a), Math.sin(a)];
        for (let i = 0; i < T; i++) { stereo[0][i] += l * o[i]; stereo[1][i] += r * o[i]; peak = Math.max(peak, Math.abs(o[i])); }
    });
    if (!stereo.every((s) => s.every(Number.isFinite))) return { error: "not finite" };
    const loud = lufs(stereo), top = Math.max(...stereo.map((s) => s.reduce((m, x) => Math.max(m, Math.abs(x)), 0)));
    if (!(loud > -60)) return { error: `silent (${loud.toFixed(1)} LUFS)` };
    // no louder than -3 dBFS, and no more than 24 dB of help
    const gain = Math.min(24, -20 - loud, -3 - 20 * Math.log10(top));
    return { gain: Math.round(gain * 2) / 2, loud, peak };
}

/** The programs shared between processes: a rendering keeps one core busy. */
async function demos(list) {
    const part = process.argv.find((a) => a.startsWith("--part="));
    if (part) {
        const [k, n] = part.slice(7).split("/").map(Number);
        for (const e of list.filter((_, i) => i % n === k)) {
            const found = await demo(e).catch((err) => ({ error: String(err.stack).slice(0, 300) }));
            console.log(JSON.stringify({ path: e.path, ...found }));
        }
        return 0;
    }
    const n = Math.max(1, cpus().length - 2);
    const texts = await Promise.all(Array.from({ length: n }, (_, k) =>
        run(process.execPath, [fileURLToPath(import.meta.url), ...process.argv.slice(2), `--part=${k}/${n}`], { maxBuffer: 1 << 26 })));
    const found = new Map(texts.flatMap((t) => t.stdout.trim().split("\n").filter(Boolean)).map((l) => JSON.parse(l)).map((f) => [f.path, f]));
    const levels = {};
    let failed = 0;
    for (const { path } of list) {
        const { gain = 0, loud, peak, error } = found.get(path) || { error: "not rendered" };
        levels[path] = gain;
        if (error) { failed++; console.log(`FAIL ${path}: ${error}`); }
        else if (peak > 1) console.log(`${path}: peak ${peak.toFixed(2)}, above full scale`);
        if (process.env.VERBOSE && loud) console.log(`${path}\t${loud.toFixed(1)}\t${peak.toFixed(3)}\t${gain}`);
    }
    if (!words.length) writeFileSync(join(WEB, "levels.json"), JSON.stringify(levels).replace(/,/g, ",\n") + "\n");
    console.log(`${list.length} demonstrations, ${list.length - failed} passed, ${failed} failed`);
    return failed ? 1 : 0;
}

const words = process.argv.slice(2).filter((a) => !a.startsWith("--"));
const list = JSON.parse(readFileSync(join(WEB, "catalog.json"), "utf8"))
    .filter((e) => !e.recording && (!words.length || words.some((w) => e.path.includes(w))));
if (process.argv.includes("--demo")) {
    rmSync(tmp, { recursive: true });
    process.exitCode = await demos(list);
    process.exit();
}
const queue = list.map((e, i) => [e, i]);
const said = [];
let failed = 0;
await Promise.all(Array.from({ length: Math.max(1, cpus().length - 2) }, async () => {
    for (let job; (job = queue.shift());) {
        const text = await check(...job).catch((err) => "FAIL " + String(err.stderr || err.message).trim().slice(-300));
        if (text.startsWith("FAIL")) failed++;
        if (text) said.push(`${job[0].path}: ${text}`);
    }
}));
rmSync(tmp, { recursive: true });
console.log(said.sort().join("\n"));
console.log(`${list.length} programs, ${list.length - failed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
