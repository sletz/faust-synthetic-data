#!/usr/bin/env python3
"""Check the Faust examples of this corpus and build its index.

For every .dsp file (all of examples/ by default, or the paths given):

1. compile it with the reference compiler, `faust -lang cpp`, and keep its
   warnings (with `faust-rs` for a file that declares `compiler "faust-rs"`:
   it uses a primitive faust does not have, such as `ondemand`);
2. read its number of inputs and outputs and its controls (`faust -json`);
3. render one second with `faustprobe --double`: an instrument with
   `[nvoices:N]` plays one note, a program with a `gate` button gets
   gate=1, a program with inputs receives white noise. The render must be
   finite and stay below +12 dB (peak 4.0); a silent output is reported;
4. play a program that has a `gate` button for each value of its menus and
   checkboxes, pressed when the smoothed controls have settled: the first
   20 ms may not peak more than ATTACK times what follows. The default
   render sees neither the other menus nor a click behind a smoothed level;
5. play chords of four notes at full velocity on an instrument with
   `[nvoices:N]` (of N notes when it has fewer voices), in several registers:
   the sum of the voices must stay below 0 dBFS (peak 1.0) with the default
   controls. A program that reads a sound file is left out: faustprobe plays a
   test sine in its place (`scripts/check_web.mjs --demo` plays the file).

The files are checked several at a time.

Usage:
    scripts/check.py [PATH...] [--index] [--quiet]

    --index   also write index.jsonl (one JSON object per example)
    --quiet   print only the failures and the summary

Exit status: 0 when every file passes, 1 otherwise.
"""

import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXAMPLES = os.path.join(ROOT, "examples")
DECLARE = re.compile(r'^\s*declare\s+(\w+)\s+"((?:[^"\\]|\\.)*)"\s*;', re.M)
ATTACK = 8.0  # the hardest attack of the corpus, that of a sampled hit, is at 4.6
# four notes each, from low to high: the loudest register is not the same for all
CHORDS = ((45, 57, 60, 64), (48, 55, 60, 64), (53, 57, 60, 65), (57, 60, 64, 69),
          (60, 64, 67, 72), (69, 72, 76, 81))
FULL_SCALE = 1.0
PEAK = re.compile(r"# out(\d+): peak=(\S+) .* finite=(\w+)")


def run(cmd, timeout=120):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout, p.stderr
    except subprocess.TimeoutExpired:
        return 124, "", "timeout after %d s" % timeout


def declares(src):
    return {k: v for k, v in DECLARE.findall(src)}


def ui_items(node, out):
    if isinstance(node, dict):
        if "type" in node and "label" in node and "address" in node:
            out.append(node)
        for v in node.values():
            ui_items(v, out)
    elif isinstance(node, list):
        for v in node:
            ui_items(v, out)
    return out


def attacks(path, items, gate):
    """[(setting, peak of the first 20 ms of a note, peak of the rest of its first second)],
    or raises RuntimeError: the default setting, then each other value of each menu (a
    number entry of 24 values at most) and checkbox, by two runs of faustprobe."""
    sr, others = 44100, [it for it in items if "init" in it or it["type"] == "checkbox"]
    init = {it["address"]: float(it.get("init", 0)) for it in others}
    settings = [("the default setting", {})]
    for it in others:
        lo, hi, step = (0, 1, 1) if it["type"] == "checkbox" else (float(it[k]) for k in ("min", "max", "step"))
        count = round((hi - lo) / step) + 1 if step > 0 else 0
        if it["type"] in ("nentry", "checkbox") and count <= 24:
            settings += [("%s = %g" % (it["label"], lo + k * step), {it["address"]: lo + k * step})
                         for k in range(count) if lo + k * step != init[it["address"]]]
    names = sorted({a for _, s in settings for a in s}) or sorted(init)[:1]
    base = ["faustprobe", "--double", "--quiet", "-I", os.path.dirname(path), "--in", "zero",
            "--at", str(sr), gate["address"] + "=1"]
    peaks = []
    with tempfile.TemporaryDirectory() as tmp:
        if names:
            points = os.path.join(tmp, "settings.csv")
            with open(points, "w") as fh:
                fh.write("\n".join([",".join(names)] + [",".join(repr(s.get(a, init[a])) for a in names)
                                                        for _, s in settings]) + "\n")
            base += ["--points", points, "--reduce", "peak"]
        for first, last in ((sr, sr + sr // 50), (sr + sr // 50, 2 * sr)):
            code, out, err = run(base + ["-n", str(last), "--skip", str(first), path])
            if code != 0:
                raise RuntimeError((out + err).strip()[-1500:])
            if names:
                rows = [l.split(",")[len(names):] for l in out.splitlines() if re.match(r"-?[0-9]", l)]
                peaks.append([max(map(float, row)) for row in rows])
            else:
                peaks.append([max(float(p) for _, p, _ in PEAK.findall(out))])
    return [(what, a, b) for (what, _), a, b in zip(settings, *peaks)]


def chords(path, voices):
    """[(notes, peak)]: each chord held for 2.4 s at velocity 127, or raises RuntimeError."""
    sr, found = 44100, []
    on, off = sr // 10, sr * 5 // 2
    for chord in CHORDS:
        notes = chord[-voices:]
        code, out, err = run(["faustprobe", "--double", "--quiet", "-I", os.path.dirname(path), "--in", "zero",
                              "--nvoices", str(voices), "-n", str(off)]
                             + [a for n in notes for a in ("--note", "%d:127@%d..%d" % (n, on, off))] + [path])
        if code != 0:
            raise RuntimeError((out + err).strip()[-1500:])
        found.append((notes, max(float(p) for _, p, _ in PEAK.findall(out + err))))
    return found


def check(path):
    rel = os.path.relpath(path, ROOT)
    res = {"path": rel, "ok": False, "errors": [], "warnings": []}
    src = open(path, encoding="utf-8").read()
    meta = declares(src)
    res["meta"] = meta
    d = os.path.dirname(path)

    # 1. reference compiler, or faust-rs when the file asks for it
    faust = meta.get("compiler", "faust")
    if faust not in ("faust", "faust-rs"):
        res["errors"].append('declare compiler: "faust" or "faust-rs", not "%s"' % faust)
        return res
    res["compiler"] = faust
    code, out, err = run([faust, "-I", d, "-lang", "cpp", "-o", os.devnull, path])
    if code != 0:
        res["errors"].append(faust + ": " + (err.strip() or out.strip())[:2000])
        return res
    if err.strip():
        res["warnings"].append(faust + ": " + err.strip()[:500])
    # an instrument's `effect` is compiled too (faustprobe runs it with --nvoices)
    if re.search(r"^\s*effect\s*=", src, re.M):
        code, out, err = run([faust, "-I", d, "-pn", "effect", "-lang", "cpp", "-o", os.devnull, path])
        if code != 0:
            res["errors"].append(faust + " -pn effect: " + (err.strip() or out.strip())[:2000])
            return res

    # 2. io and controls
    with tempfile.TemporaryDirectory() as tmp:
        code, out, err = run([faust, "-I", d, "-json", "-O", tmp, "-o", "x.cpp", path])
        js = None
        for f in os.listdir(tmp):
            if f.endswith(".json"):
                js = json.load(open(os.path.join(tmp, f)))
    if js is None:
        res["errors"].append(faust + " -json produced nothing: " + err.strip()[:500])
        return res
    res["inputs"], res["outputs"] = js.get("inputs", 0), js.get("outputs", 0)
    items = ui_items(js.get("ui", []), [])
    res["controls"] = [
        {k: it[k] for k in ("type", "label", "init", "min", "max", "step") if k in it}
        for it in items
    ]
    opts = meta.get("options", "")
    m = re.search(r"\[nvoices:(\d+)\]", opts)

    # 3. render
    cmd = ["faustprobe", "--double", "--quiet", "-I", d, "-n", "44100",
           "--fail-above", "4.0"]
    if m and int(m.group(1)) > 0:
        cmd += ["--nvoices", "4", "--note", "60:100@0..33075"]
        res["mode"] = "poly"
    else:
        if res["inputs"] > 0:
            cmd += ["--in", "white:1"]
        else:
            cmd += ["--in", "zero"]
        gates = [it for it in items if it["type"] in ("button", "checkbox")
                 and it["label"].lower() == "gate"]
        if len(gates) == 1:
            cmd += ["--set", gates[0]["address"] + "=1"]
        res["mode"] = "gate" if gates else ("effect" if res["inputs"] else "generator")
    cmd.append(path)
    code, out, err = run(cmd)
    text = out + err
    if code != 0:
        res["errors"].append("faustprobe: " + text.strip()[-1500:])
        return res
    peaks = [(int(c), float(p), f) for c, p, f in PEAK.findall(text)]
    res["peaks"] = [p for _, p, _ in peaks]
    if peaks and max(p for _, p, _ in peaks) == 0.0:
        res["warnings"].append("silent output with the default controls")

    # 4. the attack of a note
    gates = [it for it in items if it["type"] == "button" and it["label"].lower() == "gate"]
    if len(gates) == 1 and not res["inputs"]:
        try:
            found = attacks(path, items, gates[0])
        except RuntimeError as e:
            res["errors"].append("faustprobe: " + str(e))
            return res
        # under 1e-5 (-100 dB) is silence
        hard = ["%s: the attack peaks at %.3g, more than %g times the rest of the note (%.3g)" % (w, a, ATTACK, b)
                for w, a, b in found if a > ATTACK * max(b, 1e-5)]
        if hard:
            res["errors"] += hard
            return res

    # 5. the sum of the voices
    if res["mode"] == "poly" and '"type": "soundfile"' not in json.dumps(js):
        try:
            notes, peak = max(chords(path, min(4, int(m.group(1)))), key=lambda c: c[1])
        except RuntimeError as e:
            res["errors"].append("faustprobe: " + str(e))
            return res
        if peak >= FULL_SCALE:
            res["errors"].append("the notes %s at velocity 127 peak at %.3g, not below %g: lower the output gain"
                                 % (" ".join(map(str, notes)), peak, FULL_SCALE))
            return res
    res["ok"] = True
    return res


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    quiet = "--quiet" in argv
    files = []
    for a in args or [EXAMPLES]:
        if os.path.isdir(a):
            for dp, _, fs in os.walk(a):
                files += [os.path.join(dp, f) for f in fs if f.endswith(".dsp")]
        else:
            files.append(a)
    files = sorted(os.path.abspath(f) for f in files)
    results, failed = [], 0
    pool = ThreadPoolExecutor(max_workers=max(1, (os.cpu_count() or 2) - 2))
    for r in pool.map(check, files):        # in the order of the files
        results.append(r)
        if not r["ok"]:
            failed += 1
            print("FAIL", r["path"])
            for e in r["errors"]:
                print("     " + e.replace("\n", "\n     "))
        elif not quiet:
            flag = "  (%s)" % "; ".join(r["warnings"]) if r["warnings"] else ""
            print("ok  ", r["path"], "%d->%d" % (r["inputs"], r["outputs"]), r["mode"] + flag)
    if "--index" in argv:
        with open(os.path.join(ROOT, "index.jsonl"), "w", encoding="utf-8") as fh:
            for r in results:
                m = r["meta"]
                cat = os.path.dirname(os.path.relpath(os.path.join(ROOT, r["path"]), EXAMPLES))
                fh.write(json.dumps({
                    "path": r["path"],
                    "category": cat,
                    "name": m.get("name"),
                    "description": m.get("description"),
                    "tags": [t.strip() for t in m.get("tags", "").split(",") if t.strip()],
                    "license": m.get("license"),
                    "compiler": r.get("compiler", "faust"),
                    "inputs": r.get("inputs"),
                    "outputs": r.get("outputs"),
                    "controls": r.get("controls", []),
                    "checked": r["ok"],
                }, ensure_ascii=False) + "\n")
    print("\n%d files, %d passed, %d failed" % (len(files), len(files) - failed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
