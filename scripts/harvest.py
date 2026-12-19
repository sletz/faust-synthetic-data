#!/usr/bin/env python3
"""Learn from the projects of the "Powered by Faust" page, without copying them.

The page (faustwebsite, mkdocs/docs/community/powered-by-faust.md) is the
vetted list of projects that use Faust. This script reads it, finds the
entries it has not scanned yet, and for each one whose repository is on
GitHub lists its .dsp files and reads them *in memory* to record which
library functions and which language techniques they use. No code is
written to disk: the corpus takes ideas from these projects, never their
code (see AGENTS.md).

What it keeps, in harvest/projects.jsonl (one line per page entry):
anchor, name, page section, repository, commit, license mentioned on the
page, number of .dsp files, library functions used (with the number of
files), techniques, corpus categories guessed from the text and the code,
date of the scan, status.

What it writes, in harvest/COVERAGE.md: the gaps of the corpus, i.e. the
library functions, techniques and categories common in the projects and
rare in examples/, and the projects scanned in the last run with what
they could inspire. New examples are then written by hand (or by an agent)
from that report, following AGENTS.md.

Usage:
    scripts/harvest.py [--page PATH] [--limit N] [--max-files N] [--new-only]
                       [--rescan ANCHOR...] [--report-only] [--dry-run]

    Entries added to the page since the last run (found by a git diff of the
    page against the commit saved in harvest/last-page-commit) are scanned
    first, all of them; the rest of the run takes entries from the backlog,
    the entries never scanned, in the order of the page.

    --new-only      scan only the entries added since the last run
    --limit N       scan at most N entries in this run, new ones included
                    (default 20; the new entries are always all scanned)
    --max-files N   read at most N .dsp files per repository (default 25)
    --rescan A...   scan these anchors again (a project that changed)
    --report-only   rewrite COVERAGE.md from the saved state, no network
    --dry-run       list the entries that would be scanned, no network

Needs an authenticated `gh` CLI. At most one request per second.
"""

import base64
import collections
import datetime
import json
import os
import re
import subprocess
import sys
import time
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXAMPLES = os.path.join(ROOT, "examples")
STATE = os.path.join(ROOT, "harvest", "projects.jsonl")
LAST = os.path.join(ROOT, "harvest", "last-page-commit")
LOCK = os.path.join(ROOT, "harvest", ".lock")
REPORT = os.path.join(ROOT, "harvest", "COVERAGE.md")
PAGE = os.path.expanduser(
    "~/Developpements/faustwebsite/mkdocs/docs/community/powered-by-faust.md")
PAGE_URL = "https://faust.grame.fr/community/powered-by-faust/"

# library prefixes of stdfaust.lib (and a few libraries imported by name)
PREFIXES = ("aa an ba co db de dm en fd fi fa ho hy it la ma mi mo ef no os pf pl pt "
            "pm qu rm re ro sp si so sy ve vl wa wd ts ci").split()
LIBCALL = re.compile(r"\b(%s)\.([A-Za-z_]\w*)" % "|".join(PREFIXES))
LICENSE = re.compile(
    r"\b(MIT|BSD[-\w.]*|Apache[-\w.]*|ISC|Zlib|MPL[-\w.]*|LGPL[-\w.+]*|AGPL[-\w.+]*|"
    r"GPL[-\w.+]*|CC[- ]BY[-\w.]*|CC0|STK[-\w.]*|Unlicense|public domain|proprietary)\b", re.I)

# language techniques: a name and a regular expression over the code
TECHNIQUES = {
    "recursion (~)": r"~",
    "delay (@)": r"@\s*[\w(]",
    "rdtable": r"\brdtable\b",
    "rwtable": r"\brwtable\b",
    "waveform": r"\bwaveform\s*\{",
    "soundfile": r"\bsoundfile\s*\(",
    "ondemand": r"\bondemand\b",
    "par/seq/sum/prod": r"\b(par|seq|sum|prod)\s*\(\s*\w+\s*,",
    "pattern matching (case)": r"\bcase\s*\{",
    "with block": r"\bwith\s*\{",
    "letrec": r"\bletrec\s*\{",
    "environment": r"\benvironment\s*\{",
    "polyphony (nvoices)": r"nvoices\s*:",
    "effect definition": r"^\s*effect\s*=",
    "MIDI metadata": r"\[midi:",
    "sensor metadata (acc/gyr)": r"\[(acc|gyr):",
    "hardware metadata": r"\[(knob|switch|toggle|foot|OWL|BELA|gpio):",
    "bargraph": r"[hv]bargraph\s*\(",
    "attach": r"\battach\s*\(",
    "ffunction/fvariable": r"\b(ffunction|fvariable|fconstant)\s*\(",
    "route": r"\broute\s*\(",
}

# corpus categories guessed from the page text and the library calls
KEYWORDS = [
    ("effects/delays", r"\b(delay|echo|ping[- ]pong|multi-?tap)"),
    ("effects/reverbs", r"\breverb|\bplate\b|\bFDN\b|\bre\."),
    ("effects/modulation", r"\b(chorus|flanger|phaser|tremolo|vibrato|leslie|rotary|ring mod)|\bpf\."),
    ("effects/distortion", r"\b(distortion|overdrive|fuzz|saturat|waveshap|clipp|wavefold)|\baa\."),
    ("effects/amps-and-pedals", r"\b(amp\b|amplifier|cabinet|pedal|wah|tone ?stack|guitar)|\b(ts|wd)\."),
    ("effects/filters-and-eq", r"\b(EQ\b|equali[sz]|filter|crossover|biquad|ladder)"),
    ("effects/dynamics", r"\b(compressor|limiter|gate\b|expander|transient|de-?esser|loudness|ducking)|\bco\."),
    ("effects/pitch-and-time", r"\b(pitch[- ]shift|harmoni[sz]|looper|freeze|stutter|beat repeat|doubl)"),
    ("effects/spectral", r"\b(vocoder|spectral|filter ?bank|frequency shift)"),
    ("effects/lo-fi", r"\b(bit ?crush|lo-?fi|sample[- ]rate reduc|vinyl|cassette|8-bit|retro)"),
    ("synthesizers/oscillators", r"\b(oscillator|polyblep|band-?limited|noise generator)|\bos\."),
    ("synthesizers/subtractive", r"\b(subtractive|virtual analog|monosynth|polysynth|acid|pad\b)"),
    ("synthesizers/fm-and-pm", r"\b(FM\b|frequency modulation|phase modulation|operator)"),
    ("synthesizers/additive-and-organ", r"\b(additive|organ|drawbar|tonewheel|drone)"),
    ("synthesizers/wavetable", r"\b(wavetable|wave ?table)"),
    ("synthesizers/drums", r"\b(drum|kick|snare|hi-?hat|percussion|808)"),
    ("synthesizers/granular", r"\b(granular|grain)"),
    ("synthesizers/voice-and-formant", r"\b(formant|vowel|singing|voice synth|vocal synth|choir)"),
    ("physical-models/strings", r"\b(karplus|waveguide|plucked|bowed|string model|guitar model)"),
    ("physical-models/winds-and-brass", r"\b(flute|clarinet|brass|trombone|saxophone|wind instrument)"),
    ("physical-models/percussion-modal", r"\b(modal|bell|marimba|membrane|resonator)"),
    ("physical-models/mass-interaction", r"\b(mass-interaction|mass-spring|\bmi\.)"),
    ("spatial", r"\b(ambisonic|binaural|spatiali|panning|wave field|WFS|VBAP|HOA)|\b(ho|sp)\."),
    ("control", r"\b(sequencer|arpeggiat|envelope|LFO|clock)|\ben\."),
    ("analysis", r"\b(meter|analy[sz]|tuner|pitch detect|onset|loudness)|\ban\."),
    ("generative", r"\b(generative|feedback system|chaos|chaotic|sonification|ecosystem|self-oscillat)"),
    ("utilities", r"\b(mixer|crossfad|routing|matrix|test signal)"),
    ("interfaces", r"\b(MIDI|OSC\b|sensor|accelerometer|gyroscope|smartphone|knob)"),
]


def slugify(text):
    """The anchor mkdocs gives a heading (Python-Markdown's default slugify)."""
    text = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    text = re.sub(r"[^\w\s-]", "", text).strip().lower()
    return re.sub(r"[-\s]+", "-", text)


def strip_links(md):
    return re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", md)


def parse_page(text):
    """Entries of the page: one per ### or #### heading after the map."""
    entries, section, cur = [], None, None
    for line in text.split("\n"):
        m = re.match(r"^(#{2,4}) (.*)$", line)
        if m:
            level, title = len(m.group(1)), m.group(2).strip()
            if level == 2:
                section, cur = strip_links(title), None
                continue
            if section in (None, "Featured", "Project World Map", "Archive"):
                cur = None
                continue
            name = strip_links(title)
            cur = {"anchor": slugify(name), "name": name, "section": section,
                   "heading": title, "text": ""}
            entries.append(cur)
        elif cur is not None and line and not line.startswith("<div"):
            cur["text"] += line + "\n"
    return entries


def github_repo(entry):
    """The repository to scan: the [source] link, else the first GitHub link."""
    src = re.search(r"\[source\]\((https://github\.com/[^)\s]+)\)", entry["text"])
    urls = ([src.group(1)] if src else []) + re.findall(
        r"https://github\.com/[\w.-]+/[\w.-]+", entry["heading"] + " " + entry["text"])
    for u in urls:
        m = re.match(r"https://github\.com/([\w.-]+)/([\w.-]+)", u)
        if m and m.group(1) not in ("orgs", "topics", "sponsors"):
            return "%s/%s" % (m.group(1), re.sub(r"\.git$", "", m.group(2)))
    return None


def guess_categories(text, calls):
    hay = text + " " + " ".join(calls)
    return [c for c, rx in KEYWORDS if re.search(rx, hay, re.I)]


_last = [0.0]


def gh(path, raw=False):
    """One GitHub API request, at most one per second."""
    wait = 1.0 - (time.time() - _last[0])
    if wait > 0:
        time.sleep(wait)
    _last[0] = time.time()
    cmd = ["gh", "api", path]
    if raw:
        cmd += ["-H", "Accept: application/vnd.github.raw", "--allow-escape-sequences"]
    p = subprocess.run(cmd, capture_output=True, text=not raw, timeout=60)
    if p.returncode != 0:
        err = p.stderr if isinstance(p.stderr, str) else p.stderr.decode("utf-8", "replace")
        raise RuntimeError(err.strip()[:300])
    if raw:
        return p.stdout.decode("utf-8", "replace")
    return json.loads(p.stdout)


def scan(entry, max_files):
    rec = {k: entry[k] for k in ("anchor", "name", "section")}
    lic = LICENSE.findall(entry["text"])
    rec["license_on_page"] = sorted(set(lic))
    rec["scanned"] = datetime.date.today().isoformat()
    repo = github_repo(entry)
    rec["repo"] = repo
    calls = collections.Counter()
    techniques = collections.Counter()
    if not repo:
        rec["status"] = "no-github-repo"
    else:
        try:
            info = gh("repos/%s" % repo)
            repo = info["full_name"]  # follows renames
            rec["repo"] = repo
            branch = info["default_branch"]
            tree = gh("repos/%s/git/trees/%s?recursive=1" % (repo, branch))
            rec["commit"] = tree["sha"]
            dsps = [t["path"] for t in tree.get("tree", [])
                    if t["type"] == "blob" and t["path"].endswith(".dsp")]
            rec["dsp_files"] = len(dsps)
            # spread the reads over the repository rather than its first folder
            step = max(1, len(dsps) // max_files) if dsps else 1
            for p in dsps[::step][:max_files]:
                q = "/".join(seg.replace("%", "%25").replace(" ", "%20").replace("#", "%23")
                             .replace("?", "%3F") for seg in p.split("/"))
                code = gh("repos/%s/contents/%s?ref=%s" % (repo, q, rec["commit"]), raw=True)
                code = re.sub(r"//[^\n]*|/\*.*?\*/", " ", code, flags=re.S)  # no comments
                calls.update(set("%s.%s" % m for m in LIBCALL.findall(code)))
                techniques.update(t for t, rx in TECHNIQUES.items() if re.search(rx, code, re.M))
            rec["status"] = "scanned" if dsps else "no-dsp"
        except Exception as e:  # noqa: BLE001 - kept in the state, retried with --rescan
            rec["status"] = "error: %s" % e
    rec["library_calls"] = dict(calls.most_common())
    rec["techniques"] = dict(techniques.most_common())
    rec["categories"] = guess_categories(strip_links(entry["text"]), calls)
    return rec


def git(page, *args):
    p = subprocess.run(["git", "-C", os.path.dirname(page)] + list(args),
                       capture_output=True, text=True)
    return p.stdout if p.returncode == 0 else None


def page_at(page, commit):
    """The page as it was at a commit of its repository, or None."""
    top = (git(page, "rev-parse", "--show-toplevel") or "").strip()
    if not top or not commit:
        return None
    return git(page, "show", "%s:%s" % (commit, os.path.relpath(os.path.realpath(page),
                                                                   os.path.realpath(top))))


def load_state():
    state = {}
    if os.path.exists(STATE):
        for line in open(STATE, encoding="utf-8"):
            if line.strip():
                r = json.loads(line)
                state[r["anchor"]] = r
    return state


def save_state(state):
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    with open(STATE, "w", encoding="utf-8") as fh:
        for a in sorted(state):
            fh.write(json.dumps(state[a], ensure_ascii=False, sort_keys=True) + "\n")


def corpus():
    """Library calls, techniques and example counts of examples/."""
    calls, techs, cats = collections.Counter(), collections.Counter(), collections.Counter()
    for dp, _, fs in os.walk(EXAMPLES):
        for f in fs:
            if not f.endswith(".dsp"):
                continue
            code = open(os.path.join(dp, f), encoding="utf-8").read()
            code = re.sub(r"//[^\n]*|/\*.*?\*/", " ", code, flags=re.S)
            calls.update(set("%s.%s" % m for m in LIBCALL.findall(code)))
            techs.update(t for t, rx in TECHNIQUES.items() if re.search(rx, code, re.M))
            cats[os.path.relpath(dp, EXAMPLES)] += 1
    return calls, techs, cats


def report(state, scanned_now):
    ccalls, ctechs, ccats = corpus()
    # one count per repository: several entries can point to the same one
    # (six hardware entries link to grame-cncm/faust)
    seen, scanned = set(), []
    for r in sorted(state.values(), key=lambda r: r["anchor"]):
        if r["status"] == "scanned" and r["repo"] not in seen:
            seen.add(r["repo"])
            scanned.append(r)
    pcalls, ptechs, pcats = collections.Counter(), collections.Counter(), collections.Counter()
    for r in scanned:
        pcalls.update(r["library_calls"].keys())
        ptechs.update(r["techniques"].keys())
    for r in state.values():
        pcats.update(r["categories"])
    n_ex = sum(ccats.values())
    out = ["# Coverage of the corpus against Powered by Faust", "",
           "Written by `scripts/harvest.py` on %s. Entries in the state: %d, "
           "repositories scanned with .dsp files: %d. Examples in the corpus: %d." % (
               datetime.date.today().isoformat(), len(state), len(scanned), n_ex), "",
           "The projects are a source of ideas, never of code: write new, original "
           "examples for the gaps below, following AGENTS.md.", ""]

    out += ["## Categories", "",
            "Projects whose text or code points to the category, against examples in it. "
            "The categories with the most projects per example come first.", "",
            "| category | projects | examples | projects per example |",
            "| :--- | ---: | ---: | ---: |"]
    rows = [(c, pcats[c], ccats.get(c, 0)) for c, _ in KEYWORDS]
    rows.sort(key=lambda r: -r[1] / (r[2] + 1))
    out += ["| `%s` | %d | %d | %.1f |" % (c, p, e, p / max(e, 1)) for c, p, e in rows]

    out += ["", "## Library functions used by projects and absent from the corpus", "",
            "| function | projects | examples |", "| :--- | ---: | ---: |"]
    gaps = [(f, n) for f, n in pcalls.most_common() if ccalls.get(f, 0) == 0 and n >= 2]
    out += ["| `%s` | %d | 0 |" % (f, n) for f, n in gaps[:60]] or ["| (none) | | |"]

    out += ["", "## Techniques", "",
            "| technique | projects | examples |", "| :--- | ---: | ---: |"]
    out += ["| %s | %d | %d |" % (t, ptechs.get(t, 0), ctechs.get(t, 0)) for t in TECHNIQUES]

    out += ["", "## Scanned in the last run", ""]
    if not scanned_now:
        out.append("(nothing new)")
    for r in scanned_now:
        new = [f for f in r["library_calls"] if ccalls.get(f, 0) == 0]
        out.append("- [%s](%s#%s) (%s, %s): %s%s" % (
            r["name"], PAGE_URL, r["anchor"], r["section"], r["status"],
            ", ".join("`%s`" % c for c in r["categories"]) or "no category guessed",
            "; functions new to the corpus: " + ", ".join("`%s`" % f for f in new[:12])
            if new else ""))
    os.makedirs(os.path.dirname(REPORT), exist_ok=True)
    with open(REPORT, "w", encoding="utf-8") as fh:
        fh.write("\n".join(out) + "\n")


def main(argv):
    def opt(name, default):
        return argv[argv.index(name) + 1] if name in argv else default

    page = opt("--page", PAGE)
    limit, max_files = int(opt("--limit", 20)), int(opt("--max-files", 25))
    rescan = []
    if "--rescan" in argv:
        rescan = [a for a in argv[argv.index("--rescan") + 1:] if not a.startswith("--")]
    state = load_state()
    if "--report-only" in argv:
        report(state, [])
        print("wrote", os.path.relpath(REPORT, ROOT))
        return 0
    entries = parse_page(open(page, encoding="utf-8").read())
    # entries added to the page since the last run that saw it whole come first,
    # then the backlog in the order of the page
    last = open(LAST).read().strip() if os.path.exists(LAST) else None
    old = page_at(page, last)
    known = {e["anchor"] for e in parse_page(old)} if old else None
    new = [e for e in entries if known is not None and e["anchor"] not in known
           and e["anchor"] not in state]
    backlog = [e for e in entries if e["anchor"] not in state and e not in new]
    again = [e for e in entries if e["anchor"] in rescan and e["anchor"] in state]
    todo = new + again + ([] if "--new-only" in argv else backlog[:max(0, limit - len(new))])
    left = len(backlog) - len([e for e in todo if e in backlog])
    print("%d entries on the page, %d new since %s, %d in the backlog"
          % (len(entries), len(new), (last or "no previous run")[:10], len(backlog)))
    if "--dry-run" in argv:
        for e in todo:
            print("%s %-40s %-32s %s" % ("+" if e in new else " ", e["anchor"],
                                         e["section"][:32], github_repo(e) or "-"))
        print("%d to scan in this run, %d left in the backlog after it" % (len(todo), left))
        return 0
    if os.path.exists(LOCK):
        print("another harvest.py is running (%s): try again when it ends" % LOCK)
        return 1
    os.makedirs(os.path.dirname(LOCK), exist_ok=True)
    open(LOCK, "w").write(str(os.getpid()))
    try:
        return run(page, todo, state, max_files, left)
    finally:
        os.remove(LOCK)


def run(page, todo, state, max_files, left):
    done = []
    for e in todo:
        r = scan(e, max_files)
        state[r["anchor"]] = r
        done.append(r)
        save_state(state)  # after each project, so an interrupted run loses nothing
        print("%-40s %-15s %3s dsp  %s" % (r["anchor"], r["status"][:15],
                                           r.get("dsp_files", "-"), ", ".join(r["categories"][:3])))
    report(state, done)
    # remember the page's commit: the next run takes the entries added after it
    # as new (the entries not scanned yet stay in the backlog)
    head = (git(page, "rev-parse", "HEAD") or "").strip()
    committed = page_at(page, head)
    if committed:
        with open(LAST, "w") as fh:
            fh.write(head + "\n")
    print("\n%d scanned, %d entries left in the backlog; report in %s"
          % (len(done), left, os.path.relpath(REPORT, ROOT)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
