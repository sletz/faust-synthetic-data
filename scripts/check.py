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
   finite and stay below +12 dB (peak 4.0); a silent output is reported.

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

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXAMPLES = os.path.join(ROOT, "examples")
DECLARE = re.compile(r'^\s*declare\s+(\w+)\s+"((?:[^"\\]|\\.)*)"\s*;', re.M)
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
    for f in files:
        r = check(f)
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
