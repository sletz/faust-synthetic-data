// The controls of a Faust program, drawn from the `ui` of its JSON
// description: groups, sliders, knobs, menus, radio buttons, meters.

const el = (tag, cls, ...children) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    e.append(...children.filter((c) => c != null));
    return e;
};
const svg = (tag, attributes) => {
    const e = document.createElementNS("http://www.w3.org/2000/svg", tag);
    for (const [k, v] of Object.entries(attributes)) e.setAttribute(k, v);
    return e;
};
const metaOf = (item) => Object.assign({}, ...(item.meta || []));
const nameless = (label) => !label || label.startsWith("0x");
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));

/** The choices of [style:menu{'a':0;'b':1}] and [style:radio{...}] (the compiler writes the quotes as -). */
const choices = (style) => [...style.matchAll(/['-]([^;]*?)['-]\s*:\s*(-?[\d.]+)/g)].map((m) => [m[1], +m[2]]);

function decimals(step) {
    if (!step || step >= 1) return 0;
    return Math.min(4, Math.ceil(-Math.log10(step) - 1e-9));
}
function text(item, unit, v) {
    let d = decimals(item.step);
    const a = Math.abs(v);
    if (a >= 1000) d = 0; else if (a >= 100) d = Math.min(d, 1);
    return v.toFixed(d).replace(/^-(0\.?0*)$/, "$1") + (unit ? ` ${unit}` : "");
}

/** Position 0..1 on the travel of a slider, and back. */
function travel(item, scale) {
    const { min, max } = item;
    if (scale === "log" && min > 0) return [(v) => Math.log(v / min) / Math.log(max / min), (p) => min * (max / min) ** p];
    if (scale === "exp") {
        const k = Math.E - 1;
        return [(v) => (Math.exp((v - min) / (max - min)) - 1) / k, (p) => min + (max - min) * Math.log(1 + p * k)];
    }
    return [(v) => (v - min) / (max - min), (p) => min + p * (max - min)];
}
const quantize = (item, v) => clamp(item.step ? item.min + Math.round((v - item.min) / item.step) * item.step : v, item.min, item.max);

/**
 * The compiler sorts the items by their label, as text: 0, 1, 10, 11, 2... or
 * [99] before [9]. Put them back in the order of the numbers: those the
 * program gives ([0], [1]...), or those in labels that differ by nothing else.
 */
function inOrder(items) {
    const given = (i) => (i.meta || []).map((m) => Object.keys(m)[0]).find((k) => /^\d+$/.test(k));
    const sorted = (list, key) => list.map((i) => [key(i), i]).sort((x, y) => x[0] - y[0]).map(([, i]) => i);
    if (items.every((i) => given(i) !== undefined)) return sorted(items, (i) => +given(i));
    const shape = (i) => given(i) === undefined && /\d/.test(i.label) ? i.label.replace(/\d+/, "#") : null;
    const out = [];
    for (let a = 0, b; a < items.length; a = b) {
        const s = shape(items[a]);
        b = a + 1;
        if (s) while (b < items.length && shape(items[b]) === s) b++;
        out.push(...(b - a > 1 ? sorted(items.slice(a, b), (i) => +i.label.match(/\d+/)[0]) : items.slice(a, b)));
    }
    return out;
}

let ids = 0;

/**
 * Draw `ui` in `root`.
 * hidden(item) leaves an item out, change(address, value) is called when the
 * user moves a control, tell(text) shows the tooltip of the control in use.
 * Returns { address: { set(value), init } }.
 */
export function draw(root, ui, { hidden, change, tell }) {
    const controls = {};
    root.replaceChildren();

    function widget(item) {
        const meta = metaOf(item), unit = meta.unit || "", style = meta.style || "";
        const label = el("span", "label", item.label);
        const send = (v) => change(item.address, v);
        const out = el("output");
        const id = `c${ids++}`;
        let box, set, narrow = false;
        const show = (v) => { out.textContent = text(item, unit, v); };

        if (item.type === "button") {
            const b = el("button", "push", item.label);
            b.type = "button";
            const press = (on) => { if (b.classList.contains("down") !== on) { b.classList.toggle("down", on); send(+on); } };
            b.onpointerdown = (e) => { b.setPointerCapture(e.pointerId); press(true); };
            b.onpointerup = b.onpointercancel = () => press(false);
            b.onkeydown = (e) => { if ((e.key === " " || e.key === "Enter") && !e.repeat) { e.preventDefault(); press(true); } };
            b.onkeyup = (e) => { if (e.key === " " || e.key === "Enter") press(false); };
            b.onblur = () => press(false);
            box = el("div", "ctl", b);
            b.style.gridColumn = "1 / -1";
            set = (v) => b.classList.toggle("down", v > 0);
        } else if (item.type === "checkbox") {
            const c = el("input");
            c.type = "checkbox"; c.id = id;
            c.onchange = () => send(+c.checked);
            box = el("div", "ctl", el("label", "switch wide", c, el("span", "", item.label)));
            narrow = item.label.length < 7;
            if (narrow) box.classList.add("fixed");
            set = (v) => { c.checked = v > 0; };
        } else if (/bargraph$/.test(item.type)) {
            const at = (v) => clamp((v - item.min) / (item.max - item.min), 0, 1) || 0;
            if (style.startsWith("led")) {
                const led = el("div", "led wide");
                led.style.width = "18px";
                box = el("div", "ctl", label, null, led);
                set = (v) => { led.style.background = `color-mix(in srgb, var(--orange) ${Math.round(100 * at(v))}%, var(--line))`; };
            } else {
                const bar = el("i"), tall = item.type === "vbargraph";
                const meter = style.startsWith("numerical") ? null : el("div", "meter wide", bar);
                box = tall && meter ? el("div", "fader", out, el("div", "well", meter), label) : el("div", "ctl", label, out, meter);
                narrow = tall && !!meter;
                set = (v) => { show(v); bar.style.transform = `scale${tall ? "Y" : "X"}(${at(v)})`; };
            }
        } else if (/^(menu|radio)\{/.test(style)) {
            const list = choices(style);
            if (style.startsWith("menu")) {
                const s = el("select", "wide", ...list.map(([t, v]) => Object.assign(el("option", "", t), { value: v })));
                s.id = id;
                s.onchange = () => send(+s.value);
                set = (v) => { s.value = list.reduce((a, b) => Math.abs(b[1] - v) < Math.abs(a[1] - v) ? b : a, list[0])[1]; };
                const l = el("label", "label", item.label);
                l.htmlFor = id;
                box = el("div", "ctl", l, null, s);
            } else {
                const buttons = list.map(([t, v]) => {
                    const b = el("button", "", t);
                    b.type = "button";
                    b.onclick = () => { set(v); send(v); };
                    return b;
                });
                const row = el("div", "radio wide", ...buttons);
                row.setAttribute("role", "group"); row.setAttribute("aria-label", item.label);
                set = (v) => buttons.forEach((b, i) => b.setAttribute("aria-pressed", String(Math.abs(list[i][1] - v) < 1e-6)));
                box = el("div", "ctl", label, null, row);
            }
        } else if (item.type === "nentry" && !style.startsWith("knob")) {
            const n = el("input"), step = (k) => {
                const b = el("button", "", k < 0 ? "−" : "+");
                b.type = "button";
                b.setAttribute("aria-label", `${item.label}: ${k < 0 ? "less" : "more"}`);
                b.onclick = () => { const v = quantize(item, +n.value + k * (item.step || 1)); set(v); send(v); };
                return b;
            };
            Object.assign(n, { type: "number", id, min: item.min, max: item.max, step: item.step || "any" });
            n.onchange = () => { const v = quantize(item, Number.isFinite(n.valueAsNumber) ? n.valueAsNumber : item.init); set(v); send(v); };
            const l = el("label", "label", item.label);
            l.htmlFor = id;
            box = el("div", "ctl", l, unit ? el("output", "", unit) : null, el("div", "number wide", step(-1), n, step(1)));
            set = (v) => { n.value = +v.toFixed(decimals(item.step)); };
        } else {
            const [toP, fromP] = travel(item, meta.scale);
            let value = item.init;
            const aria = (e) => { e.setAttribute("aria-valuetext", text(item, unit, value)); };
            if (style.startsWith("knob")) {
                const A = 135, R = 23, point = (deg, r) => [30 + r * Math.sin(deg * Math.PI / 180), 30 - r * Math.cos(deg * Math.PI / 180)];
                const arc = (to) => { const [x, y] = point(-A, R), [u, w] = point(to, R); return `M${x} ${y}A${R} ${R} 0 ${to + A > 180 ? 1 : 0} 1 ${u} ${w}`; };
                const s = svg("svg", { viewBox: "0 0 60 60", role: "slider", tabindex: 0, "aria-label": item.label, "aria-valuemin": item.min, "aria-valuemax": item.max });
                const fill = svg("path", { class: "arc fill" }), hand = svg("path", { class: "hand" });
                s.append(svg("circle", { cx: 30, cy: 30, r: 15 }), svg("path", { class: "arc", d: arc(A) }), fill, hand);
                set = (v) => {
                    value = v;
                    const deg = -A + 2 * A * clamp(toP(v), 0, 1), [x, y] = point(deg, 6), [u, w] = point(deg, 14);
                    fill.setAttribute("d", arc(Math.max(deg, -A + 0.1))); hand.setAttribute("d", `M${x} ${y}L${u} ${w}`);
                    s.setAttribute("aria-valuenow", v); aria(s); show(v);
                };
                const go = (p) => { const v = quantize(item, fromP(clamp(p, 0, 1))); set(v); send(v); };
                let from = null;
                s.onpointerdown = (e) => { s.setPointerCapture(e.pointerId); from = [e.clientY, e.clientX, toP(value)]; s.focus({ preventScroll: true }); };
                s.onpointermove = (e) => { if (from) go(from[2] + ((from[0] - e.clientY) + (e.clientX - from[1])) / (e.shiftKey ? 900 : 180)); };
                s.onpointerup = s.onpointercancel = () => { from = null; };
                s.onkeydown = (e) => {
                    const k = { ArrowUp: .01, ArrowRight: .01, ArrowDown: -.01, ArrowLeft: -.01, PageUp: .1, PageDown: -.1 }[e.key];
                    if (k) { e.preventDefault(); let v = quantize(item, fromP(clamp(toP(value) + k, 0, 1))); if (v === value) v = quantize(item, value + Math.sign(k) * item.step); set(v); send(v); }
                };
                s.ondblclick = () => { set(item.init); send(item.init); };
                box = el("div", "knob", s, label, out);
                narrow = true;
            } else {
                const r = el("input");
                Object.assign(r, { type: "range", id, min: 0, max: 1, step: "any" });
                set = (v) => { value = v; const p = clamp(toP(v), 0, 1); r.value = p; r.style.setProperty("--p", `${100 * p}%`); aria(r); show(v); };
                r.oninput = () => { const v = quantize(item, fromP(+r.value)); value = v; r.style.setProperty("--p", `${100 * r.value}%`); aria(r); show(v); send(v); };
                r.onkeydown = (e) => {      // one step of the program, or a hundredth of the travel if it is larger
                    const k = { ArrowUp: 1, ArrowRight: 1, ArrowDown: -1, ArrowLeft: -1, PageUp: 10, PageDown: -10 }[e.key];
                    if (!k) return;
                    e.preventDefault();
                    let v = quantize(item, fromP(clamp(toP(value) + k / 100, 0, 1)));
                    if (v === value) v = quantize(item, value + Math.sign(k) * item.step);
                    set(v); send(v);
                };
                r.ondblclick = () => { set(item.init); send(item.init); };
                const l = el("label", "label", item.label);
                l.htmlFor = id;
                if (item.type === "vslider") { box = el("div", "fader", out, el("div", "well", r), l); narrow = true; }
                else box = el("div", "ctl", l, out, r);
            }
        }
        if (meta.tooltip) {
            box.title = meta.tooltip;
            const say = () => tell(`${item.label}: ${meta.tooltip}`);
            box.addEventListener("pointerenter", say); box.addEventListener("focusin", say);
        }
        const init = item.init ?? (/bargraph$/.test(item.type) ? item.min : 0);
        set(init);
        controls[item.address] = { set, init, input: !/bargraph$/.test(item.type) };
        return { box, narrow, plain: !narrow };
    }

    function group(item, depth) {
        const items = inOrder(item.items);
        const parts = items.map((i) => i.items ? group(i, depth + 1) : i.type === "soundfile" || hidden(i, metaOf(i)) ? null : widget(i)).filter(Boolean);
        if (!parts.length) return null;
        const body = el("div", "g-body");
        const box = el("div", `group g-${item.type === "vgroup" ? "v" : "h"}`);
        if (item.title || (depth && !nameless(item.label))) box.append(el("h4", "", item.title || item.label));
        // a column of faders and knobs only is drawn as a row: they are narrow
        const narrow = parts.every((p) => p.narrow);
        if (narrow) box.className = "group g-h";
        // and a row of plain sliders as a grid, where they line up
        else if (item.type === "hgroup" && parts.every((p) => p.plain)) box.className = "group g-v";
        if (narrow && parts.length < 3 && depth) box.classList.add("narrow");
        if (item.type === "tgroup") {
            const names = items.filter((i) => !hidden(i, metaOf(i))).map((i) => i.label);
            const tabs = parts.map((p, k) => {
                const b = el("button", "pill", names[k] || String(k + 1));
                b.type = "button";
                b.onclick = () => parts.forEach((q, j) => { q.box.hidden = j !== k; tabs[j].setAttribute("aria-pressed", String(j === k)); });
                p.box.querySelector(":scope > h4")?.remove();
                return b;
            });
            box.append(el("div", "g-tabs", ...tabs));
            queueMicrotask(() => tabs[0].click());
        }
        // among other things, the faders that follow each other share a row
        let row = null;
        for (const p of parts) {
            if (narrow || !p.narrow || p.box.classList.contains("group")) { row = null; body.append(p.box); continue; }
            if (!row) { row = el("div", "row"); body.append(row); }
            row.append(p.box);
        }
        // the strips of a mixing desk stand side by side
        if (item.type === "hgroup" && parts.length > 2 && parts.every((p) => p.box.querySelector(".fader"))) box.classList.add("desk");
        box.append(body);
        return { box, narrow: narrow && parts.length < 3 };
    }

    for (const item of ui) {
        const g = item.items ? group(item, 0) : null;
        if (g) root.append(g.box);
    }
    return controls;
}
