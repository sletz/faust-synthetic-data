#!/usr/bin/env python3
"""Check the programs of IDIOMS.md and write them as data.

An idiom is a `### ` section with one program labelled `write` and at most one
other, in a fenced block (```faust LABEL). What each label promises is checked
with faust and faust-rs, `import("stdfaust.lib");` being added:

    write     compiles, and its output is finite
    instead   the same number of inputs and outputs and the same samples as
              `write`, within 1e-9 of its peak, at 44.1 and 96 kHz
    wrong     compiles, and its samples differ from those of `write` at one of
              these rates
    fails     neither compiler accepts it

The programs with inputs receive white noise. The files named after `Example:`
must exist in examples/.

Usage:
    scripts/check_idioms.py [--index]

    --index   also write idioms.jsonl (one JSON object per idiom)

Exit status: 0 when everything holds, 1 otherwise.
"""

import concurrent.futures
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LABELS = ("write", "instead", "wrong", "fails")
RATES = (44100, 96000)
TOLERANCE = "1e-9"


def run(cmd):
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    return p.returncode, p.stdout, p.stderr


def parse(text):
    """The idioms of the document: title, section, why, programs, examples."""
    idioms, section = [], ""
    for part in re.split(r"^(?=###? )", text, flags=re.M):
        if part.startswith("## "):
            section = part.splitlines()[0][3:].strip()
        if not part.startswith("### "):
            continue
        title, body = part.split("\n", 1)
        programs = re.findall(r"^```faust(?: (\w+))?\n(.*?)^```$", body, flags=re.M | re.S)
        prose = re.sub(r"^```.*?^```$", "", body, flags=re.M | re.S)
        why, _, example = prose.partition("\nExample: ")
        idioms.append({
            "idiom": title[4:].strip(),
            "section": section,
            "why": " ".join(why.split()),
            "programs": programs,
            "examples": re.findall(r"`([\w/-]+\.dsp)`", example),
        })
    return idioms


def check(idiom):
    errors = []
    labels = [label for label, _ in idiom["programs"]]
    if labels.count("write") != 1 or len(set(labels)) != len(labels) or not set(labels) <= set(LABELS):
        return ["programs labelled %s: one `write` and at most one of each other is expected" % labels]
    if not idiom["examples"]:
        errors.append("no example")
    for e in idiom["examples"]:
        if not os.path.exists(os.path.join(ROOT, "examples", e)):
            errors.append("no such example: " + e)

    with tempfile.TemporaryDirectory() as tmp:
        path = {}
        for label, code in idiom["programs"]:
            path[label] = os.path.join(tmp, label + ".dsp")
            with open(path[label], "w") as f:
                f.write('import("stdfaust.lib");\n' + code)
            for compiler in ("faust", "faust-rs"):
                status, out, err = run([compiler, "-lang", "cpp", "-o", os.devnull, path[label]])
                if label == "fails" and status == 0:
                    errors.append("`fails` is accepted by " + compiler)
                if label != "fails" and status != 0:
                    errors.append("`%s` refused by %s: %s" % (label, compiler, (err or out).strip()[:400]))
        if errors:
            return errors

        base = ["faustprobe", "--double", "--quiet", "--in", "white:1", "-n", "20000"]
        status, out, err = run(base + [path["write"]])
        if status != 0:
            errors.append("`write` does not render: " + (out + err).strip()[-400:])
        for label in ("instead", "wrong"):
            if label not in path:
                continue
            same = []
            for rate in RATES:
                status, out, err = run(base + ["--sr", str(rate), "--rel-tolerance", TOLERANCE,
                                               "--compare", path["write"], path[label]])
                # a refusal (other inputs or outputs) is not a difference of samples
                if status != 0 and "# compare out" not in out:
                    errors.append("`%s` cannot be compared: %s" % (label, (out + err).strip()[-400:]))
                same.append(status == 0)
            if label == "instead" and not all(same):
                errors.append("`instead` does not give the samples of `write`")
            if label == "wrong" and all(same):
                errors.append("`wrong` gives the samples of `write`")
    return errors


def main(argv):
    with open(os.path.join(ROOT, "IDIOMS.md"), encoding="utf-8") as f:
        idioms = parse(f.read())
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        results = list(pool.map(check, idioms))
    failed = 0
    for idiom, errors in zip(idioms, results):
        failed += bool(errors)
        print("%s  %s" % ("FAIL" if errors else "ok  ", idiom["idiom"]))
        for e in errors:
            print("      " + e.replace("\n", "\n      "))
    print("\n%d idioms, %d passed, %d failed" % (len(idioms), len(idioms) - failed, failed))
    if "--index" in argv and not failed:
        with open(os.path.join(ROOT, "idioms.jsonl"), "w", encoding="utf-8") as f:
            for idiom in idioms:
                row = {k: idiom[k] for k in ("idiom", "section", "why")}
                row.update({label: code.rstrip("\n") for label, code in idiom["programs"]})
                row["examples"] = ["examples/" + e for e in idiom["examples"]]
                f.write(json.dumps(row, ensure_ascii=False) + "\n")
        print("wrote idioms.jsonl")
    return 1 if failed or not idioms else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
