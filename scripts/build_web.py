#!/usr/bin/env python3
"""Compile the examples to WebAssembly for the demo page of web/.

For every .dsp file listed in index.jsonl (run `scripts/check.py --index`
first), writes in web/dsp/, under the same category path:

    NAME.wasm, NAME.json        the program, and its description (controls)
    NAME.fx.wasm, NAME.fx.json  the `effect` shared by the voices, if any

and web/catalog.json, the list that the page shows. The source shown by the
page is the file of examples/ itself, never a copy. A program that calls a C
function (`ffunction`) does not run in a browser: the page plays the recording
web/sounds/NAME.flac instead.

The programs are compiled in double precision, as check.py renders them, with
the same compilers: `faust`, or `faust-rs` for a file that declares it. A
program with `[nvoices:N]` is a voice: its memory is imported, so that the
page can give the same one to the voices, the mixer and the effect.

Both compilers write in the module its JSON description, which holds the
paths of the machine it was compiled on. It is taken out: nothing reads it,
and the .json files keep only what the page needs.

Usage:
    scripts/build_web.py [PATH...] [--check]

    PATH      only these examples (the catalog always lists them all)
    --check   compile nothing, and say which files of web/ are older than
              their source, missing, or left by an example that is gone

It stops when index.jsonl does not match the files of examples/.

Exit status: 0 when everything compiles (or is up to date), 1 otherwise.
"""

import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "web", "dsp")
CATALOG = os.path.join(ROOT, "web", "catalog.json")
NVOICES = re.compile(r"\[nvoices:(\d+)\]")
OPTIONS = ["-double", "-ftz", "2"]  # wasm cannot flush the denormals itself


# --- the binary format of WebAssembly, for the two changes made to it

def leb(data, i):
    value = shift = 0
    while True:
        b = data[i]
        i += 1
        value |= (b & 0x7F) << shift
        shift += 7
        if b < 0x80:
            return value, i


def to_leb(value):
    out = bytearray()
    while True:
        b = value & 0x7F
        value >>= 7
        out.append(b | (0x80 if value else 0))
        if not value:
            return bytes(out)


def sections(wasm):
    if wasm[:8] != b"\0asm\1\0\0\0":
        raise ValueError("not a WebAssembly module")
    i = 8
    while i < len(wasm):
        kind = wasm[i]
        size, i = leb(wasm, i + 1)
        yield kind, wasm[i:i + size]
        i += size


def without_json(body):
    """The data section without the segment of the JSON description."""
    count, i = leb(body, 0)
    kept = []
    for _ in range(count):
        start = i
        if body[i] != 0 or body[i + 1] != 0x41:
            raise ValueError("unexpected data segment")
        i = body.index(0x0B, i + 2) + 1     # end of the constant offset
        size, i = leb(body, i)
        text = body[i:i + size]
        if not (text.lstrip().startswith(b"{") and b'"compile_options"' in text):
            kept.append(body[start:i + size])
        i += size
    return to_leb(len(kept)) + b"".join(kept) if kept else None


def clean(wasm, import_memory):
    """The module without its JSON and, for a voice, with an imported memory."""
    out = [bytes(wasm[:8])]
    parts = dict(sections(wasm))
    imported = b"\x03env\x06memory" in parts.get(2, b"")
    for kind, body in sections(wasm):
        if kind == 11:
            body = without_json(body)
        elif kind == 0:
            body = None
        elif import_memory and not imported and kind == 2:
            count, i = leb(body, 0)
            body = to_leb(count + 1) + b"\x03env\x06memory\x02\x00\x01" + body[i:]
        elif import_memory and not imported and kind == 5:
            body = None
        if body is not None:
            out.append(bytes([kind]) + to_leb(len(body)) + body)
    if import_memory and not imported and 2 not in parts:
        raise ValueError("a voice without any import: not handled")
    return b"".join(out)


# --- compiling

def compile_wasm(source, compiler, voice, folder, extra=()):
    """(module, description) of a program given as text."""
    with tempfile.TemporaryDirectory() as tmp:
        dsp, wasm = os.path.join(tmp, "p.dsp"), os.path.join(tmp, "p.wasm")
        with open(dsp, "w") as f:
            f.write(source)
        lang = "wasm-eb" if voice and compiler == "faust" else "wasm"
        cmd = [compiler, "-lang", lang, *OPTIONS, *extra, "-I", folder, dsp, "-o", wasm]
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        if p.returncode or not os.path.exists(wasm):
            raise RuntimeError((p.stderr or p.stdout).strip()[:600])
        with open(wasm, "rb") as f:
            module = clean(f.read(), voice)
        with open(os.path.join(tmp, "p.json")) as f:
            meta = json.load(f)
    for secret in (b"/Users/", b"/home/", tmp.encode()):
        if secret in module:
            raise RuntimeError("a path of this machine is left in the module")
    return module, meta


def describe(meta, name):
    keep = {k: meta[k] for k in ("name", "version", "compile_options", "inputs",
                                 "outputs", "size", "meta", "ui")}
    keep.update(filename=name + ".dsp", library_list=[], include_pathnames=[])
    keep["meta"] = [m for m in keep["meta"] if set(m) & {"options", "name"}]
    keep["compile_options"] = " ".join(o for o in keep["compile_options"].split()
                                       if "/" not in o)
    return keep


def poly_sources(src, compiler, folder):
    """The voice and the effect of a program that defines `effect`.

    They share the same buffers, as many as the widest of the voice, the
    inputs and the outputs of the effect."""
    whole = "dsp_code = environment {\n%s\n};\n" % src
    _, fx = compile_wasm(whole + "process = dsp_code.effect;", compiler, False, folder)
    _, one = compile_wasm(src, compiler, False, folder)
    n, ins, outs = one["outputs"], fx["inputs"], fx["outputs"]
    w = max(n, ins, outs)
    bus = lambda k: "par(i, %d, _)" % k
    if outs != w or (ins != w and ins != n):
        raise RuntimeError("effect %d -> %d after a voice of %d outputs: not handled"
                           % (ins, outs, n))
    if n == w:
        widen = bus(w)
    elif ins == w:
        widen = "%s <: %s" % (bus(n), bus(w))
    else:
        widen = "%s, par(i, %d, 0)" % (bus(n), w - n)
    narrow = bus(w) if ins == w else "%s, par(i, %d, !)" % (bus(ins), w - ins)
    return (whole + "process = dsp_code.process : (%s);" % widen,
            whole + "process = (%s) : dsp_code.effect;" % narrow)


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def target(entry, suffix):
    rel = os.path.relpath(entry["path"], "examples")
    return os.path.join(OUT, rel[:-len(".dsp")] + suffix)


def native(src):
    return re.search(r"\bffunction\s*\(", re.sub(r"//.*", "", src)) is not None


def digest(src):
    return hashlib.sha256(src.encode()).hexdigest()[:16]


def build(entry):
    path = os.path.join(ROOT, entry["path"])
    folder, name = os.path.dirname(path), os.path.basename(path)[:-len(".dsp")]
    with open(path) as f:
        src = f.read()
    if native(src):
        return entry["path"], None
    voices = NVOICES.search(src)
    compiler = entry["compiler"]
    parts = [("", src, ())]
    if voices and re.search(r"^effect\s*=", src, re.M):
        voice, fx = poly_sources(src, compiler, folder)
        parts = [("", voice, ()), (".fx", fx, ("-inpl",))]
    try:
        for suffix, text, extra in parts:
            module, meta = compile_wasm(text, compiler, bool(voices), folder, extra)
            meta = describe(meta, name)
            meta["name"] = entry["name"]
            meta["source"] = digest(src)
            write(target(entry, suffix + ".wasm"), module)
            write(target(entry, suffix + ".json"),
                  json.dumps(meta, separators=(",", ":")).encode())
        return entry["path"], None
    except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired) as e:
        return entry["path"], str(e)


# --- the list shown by the page

def catalog(entries):
    out = []
    for e in entries:
        with open(os.path.join(ROOT, e["path"])) as f:
            src = f.read()
        voices = NVOICES.search(src)
        item = {k: e[k] for k in ("path", "category", "name", "description",
                                  "tags", "license", "inputs", "outputs")}
        if voices:
            item["voices"] = int(voices.group(1))
            if os.path.exists(target(e, ".fx.wasm")):
                item["effect"] = True
                with open(target(e, ".fx.json")) as f:
                    item["outputs"] = json.load(f)["outputs"]
        if native(src):
            item["recording"] = "sounds/%s.flac" % os.path.basename(e["path"])[:-len(".dsp")]
        if e["compiler"] != "faust":
            item["compiler"] = e["compiler"]
        out.append(item)
    return "[\n" + ",\n".join(json.dumps(i, ensure_ascii=False) for i in out) + "\n]\n"


def stale(entries):
    """What --check reports: one line per file that is not up to date."""
    known = set()
    for e in entries:
        with open(os.path.join(ROOT, e["path"])) as f:
            src = f.read()
        if native(src):
            continue
        suffixes = [""]
        if NVOICES.search(src) and re.search(r"^effect\s*=", src, re.M):
            suffixes.append(".fx")
        for s in suffixes:
            known |= {target(e, s + ".wasm"), target(e, s + ".json")}
            try:
                with open(target(e, s + ".json")) as f:
                    if json.load(f).get("source") != digest(src):
                        yield "%s: older than its source" % e["path"]
            except OSError:
                yield "%s: not compiled" % e["path"]
    for folder, _, names in os.walk(OUT):
        for n in names:
            if n != ".DS_Store" and os.path.join(folder, n) not in known:
                yield "%s: no such example" % os.path.relpath(os.path.join(folder, n), ROOT)
    try:
        with open(CATALOG) as f:
            if f.read() != catalog(entries):
                yield "web/catalog.json: not up to date"
    except OSError:
        yield "web/catalog.json: missing"


def unindexed(entries):
    """The examples that index.jsonl does not hold, holds under another
    description, or holds although they are gone."""
    indexed = {e["path"]: e for e in entries}
    found = set()
    for folder, _, names in os.walk(os.path.join(ROOT, "examples")):
        for n in names:
            if n.endswith(".dsp"):
                found.add(os.path.relpath(os.path.join(folder, n), ROOT))
    for path in sorted(found ^ set(indexed)):
        yield "%s: %s" % (path, "not in index.jsonl" if path in found else "in index.jsonl, but no such file")
    for path in sorted(found & set(indexed)):
        with open(os.path.join(ROOT, path)) as f:
            src = f.read()
        if any('"%s"' % indexed[path][k] not in src for k in ("name", "description")):
            yield "%s: its name or description changed since index.jsonl was written" % path


def unlevelled(entries):
    """The examples whose loudness check_web.mjs --demo has not measured."""
    try:
        with open(os.path.join(ROOT, "web", "levels.json")) as f:
            levels = json.load(f)
    except OSError:
        levels = {}
    for e in entries:
        with open(os.path.join(ROOT, e["path"])) as f:
            if e["path"] not in levels and not native(f.read()):
                yield "%s: no level, run scripts/check_web.mjs --demo" % e["path"]


def main():
    args = sys.argv[1:]
    if any(a in ("-h", "--help") for a in args):
        print(__doc__)
        return 0
    unknown = [a for a in args if a.startswith("-") and a != "--check"]
    if unknown:
        sys.exit("unknown option %s (see --help)" % unknown[0])
    with open(os.path.join(ROOT, "index.jsonl")) as f:
        entries = [json.loads(line) for line in f]
    lines = list(unindexed(entries))
    if lines:
        print("\n".join(lines))
        sys.exit("run scripts/check.py --index --quiet first")
    if "--check" in args:
        lines = list(stale(entries)) + list(unlevelled(entries))
        print("\n".join(lines) if lines else "web/ is up to date (%d examples)" % len(entries))
        return 1 if lines else 0
    paths = {os.path.relpath(os.path.abspath(a), ROOT) for a in args}
    todo = [e for e in entries if not paths or e["path"] in paths]
    if paths - {e["path"] for e in todo}:
        sys.exit("not in index.jsonl: " + ", ".join(sorted(paths - {e["path"] for e in todo})))
    failed = 0
    with ThreadPoolExecutor(max_workers=max(1, (os.cpu_count() or 2) - 2)) as pool:
        for path, error in pool.map(build, todo):
            if error:
                failed += 1
                print("FAIL %s\n     %s" % (path, error))
    write(CATALOG, catalog(entries).encode())
    print("%d examples compiled, %d failed" % (len(todo) - failed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
