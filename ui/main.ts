import { native, on, type Info, type Loop } from "./native";

type Entry = { id: string; name?: string; rate: number; off?: boolean };
type Saved = { order: Entry[]; fade: number; live: string };
const $ = <T extends HTMLElement>(s: string) => document.querySelector<T>(s)!;
const el = <K extends keyof HTMLElementTagNameMap>(t: K, p: { [k: string]: any } = {}, ...c: (Node | string)[]) => { const e = Object.assign(document.createElement(t), p); e.append(...c); return e; };

let loops = new Map<string, Loop>(), info: Info, black = false;
let s: Saved = { order: [], fade: 3, live: "" };
const FADES: [number, string][] = [[0, "Cut"], [1, "1 s"], [3, "3 s"], [8, "8 s"]];

const inSet = () => s.order.filter(e => !e.off && loops.has(e.id));
const title = (e: Entry) => e.name || loops.get(e.id)!.name;
const poster = (l: Loop) => l.poster ?? `posters/${l.id}.jpg`;
let timer = 0; const save = () => { clearTimeout(timer); timer = window.setTimeout(() => native("save", { json: JSON.stringify(s) }), 150); };
let noteTimer = 0; const note = (t: string) => { const n = $("#note"); n.textContent = t; n.classList.add("show"); clearTimeout(noteTimer); noteTimer = window.setTimeout(() => n.classList.remove("show"), 3200); };
const attempt = async <T,>(p: Promise<T>, otherwise: string) => { try { return await p; } catch (e) { console.error(e); note(otherwise); } };

function adopt(list: Loop[]) {                       // keep the saved order, put anything new at the end
  loops = new Map(list.map(l => [l.id, l])); s.order = s.order.filter(e => loops.has(e.id));
  for (const l of list) if (!s.order.some(e => e.id === l.id)) s.order.push({ id: l.id, rate: 1 });
  if (!inSet().some(e => e.id === s.live)) s.live = inSet()[0]?.id ?? "";
}

// ---------- playing ----------
async function go(id: string, fade = s.fade) {
  const e = s.order.find(x => x.id === id); if (!e) return;
  const change = s.live !== id; s.live = id; if (black) setBlack(false, fade);
  await attempt(native("play", { id, fade, rate: e.rate }), `${title(e)} wouldn’t play. Check the file in Edit set.`);
  mark(change ? fade : 0); save();
}
function step(by: number) { const l = inSet(); if (l.length) go(l[(l.findIndex(e => e.id === s.live) + by + l.length) % l.length].id); }
function setBlack(v: boolean, fade = Math.min(s.fade, 1)) { black = v; document.body.classList.toggle("black", v); controls(); attempt(native("black", { on: v, fade }), "The screen didn’t respond. Tap Black again."); }

// ---------- drawing ----------
function top() {
  const phone = info.platform !== "mac", here = phone ? (info.platform === "web" ? "in this window" : "on this device") : "in a stage window";
  const [text, lit] = info.showing ? [info.external ? `Showing on ${info.screen || "the projector"}` : `Showing ${here}`, true] : info.external ? [`Show on ${info.screen || "the projector"}`, false] : [`No projector. Show ${here}`, false];
  const auto = phone && info.external;               // phones send to the projector by themselves
  const b = el("button", { className: "out" + (lit || auto ? " on" : ""), type: "button", onclick: async () => { if (auto) return; const i = await attempt(native("show", { on: !info.showing }), "The stage wouldn’t open. Reconnect the projector and try again."); if (i) { info = i; top(); } } }, el("i"), el("span", { textContent: auto ? `Showing on ${info.screen || "the projector"}` : text }));
  if (!auto) b.setAttribute("aria-pressed", String(info.showing));
  $("#top").replaceChildren(b, el("button", { className: "text", type: "button", textContent: "Edit set", onclick: edit }));
}
function set() {
  $("#set").replaceChildren(...inSet().map(e => {
    const l = loops.get(e.id)!, b = el("button", { className: "loop", type: "button", onclick: () => go(e.id) }, el("img", { src: poster(l), alt: "", draggable: false }), el("b", { textContent: title(e) }), el("u"));
    b.dataset.id = e.id; b.style.setProperty("--fx", (l.focus?.[0] ?? 50) + "%"); b.style.setProperty("--fy", (l.focus?.[1] ?? 50) + "%"); return b;
  })); mark(0);
}
function mark(fade: number) {
  for (const b of document.querySelectorAll<HTMLElement>(".loop")) {
    const live = b.dataset.id === s.live; b.classList.toggle("live", live); b.setAttribute("aria-pressed", String(live)); b.classList.remove("fading");
    const v = b.querySelector("video"); if (!live) { v?.remove(); continue; }
    if (fade) { b.style.setProperty("--fade", fade + "s"); void b.offsetWidth; b.classList.add("fading"); }
    if (!v && !loops.get(s.live)?.imported) {         // a small moving copy, so you can see what the room sees
      const p = el("video", { src: `previews/${s.live}.mp4`, muted: true, loop: true, autoplay: true, playsInline: true }); p.setAttribute("muted", ""); p.style.opacity = "0"; p.onplaying = () => p.style.opacity = "1"; p.onerror = () => p.remove(); b.querySelector("img")!.after(p); p.play?.().catch(() => {});
    }
    b.scrollIntoView({ block: "nearest", inline: "nearest", behavior: "smooth" });
  }
}
function controls() {
  const f = el("fieldset", {}); f.setAttribute("aria-label", "Fade time");
  f.append(...FADES.map(([v, t]) => el("label", {}, el("input", { type: "radio", name: "fade", checked: s.fade === v, onchange: () => { s.fade = v; save(); } }), t)));
  $("#controls").replaceChildren(f, el("button", { id: "black", type: "button", textContent: black ? "Bring back" : "Black", onclick: () => setBlack(!black) }));
}

// ---------- editing the set ----------
function edit() { const d = $<HTMLDialogElement>("#edit"); rows(); if (!d.open) d.showModal(); }
function rows() {
  const d = $<HTMLDialogElement>("#edit"), ol = el("ol");
  ol.append(...s.order.map(e => {
    const l = loops.get(e.id)!, li = el("li", { className: e.off ? "off" : "" }); li.dataset.id = e.id;
    const grip = el("button", { className: "grip", type: "button" }); grip.setAttribute("aria-label", `Move ${title(e)}. Use the up and down arrow keys.`); drag(grip, li, ol);
    const name = el("input", { className: "name", value: title(e), spellcheck: false, enterKeyHint: "done", onchange: () => { e.name = name.value.trim() || undefined; name.value = title(e); save(); }, onkeydown: (k: KeyboardEvent) => { if (k.key === "Enter") name.blur(); } }); name.setAttribute("aria-label", "Name");
    const rate = el("select", { onchange: () => { e.rate = +rate.value; if (e.id === s.live) native("play", { id: e.id, fade: 0, rate: e.rate }); save(); } }, ...[.5, .75, 1, 1.25, 1.5].map(r => el("option", { value: String(r), textContent: r * 100 + "%", selected: r === e.rate })));
    const use = el("input", { type: "checkbox", checked: !e.off, onchange: () => { if (!use.checked && inSet().length < 2) { use.checked = true; return note("Keep at least one loop in the set."); } e.off = !use.checked || undefined; li.classList.toggle("off", !!e.off); save(); } });
    const o = el("div", { className: "opts" }, el("label", {}, use, "In the set"), el("label", {}, "Speed", rate));
    if (l.imported) { let sure = false; const x = el("button", { className: "text", type: "button", textContent: "Delete", onclick: async () => { if (!sure) { sure = true; x.textContent = "Tap again to delete"; setTimeout(() => { sure = false; x.textContent = "Delete"; }, 3000); return; } const r = await attempt(native("remove", { id: e.id }), "That file couldn’t be deleted."); if (r) { const was = s.live; adopt(r.loops); if (was !== s.live) go(s.live); rows(); save(); note(`${l.name} deleted.`); } } }); o.append(x); }
    li.append(grip, el("img", { src: poster(l), alt: "" }), name, o); return li;
  }));
  const done = el("button", { className: "text", type: "button", textContent: "Done", onclick: () => d.close() });
  const add = el("button", { type: "button", textContent: "Add loops", onclick: async () => { add.disabled = true; add.textContent = "Adding"; const r = await attempt(native("importLoops"), "Those files couldn’t be added. Use MP4 or MOV video."); add.disabled = false; add.textContent = "Add loops"; if (r?.added) { adopt(r.loops); rows(); save(); note(r.added === 1 ? "1 loop added." : `${r.added} loops added.`); } } });
  d.replaceChildren(el("div", { className: "bar" }, el("h1", { id: "edit-title", textContent: "Edit set" }), done), ol, el("div", { className: "foot" }, add, "MP4 or MOV, 1080p works best."));
}
function drag(grip: HTMLElement, li: HTMLElement, ol: HTMLElement) {
  const commit = () => { const ids = [...ol.children].map(c => (c as HTMLElement).dataset.id!); s.order.sort((a, b) => ids.indexOf(a.id) - ids.indexOf(b.id)); save(); };
  grip.onkeydown = k => { const up = k.key === "ArrowUp", dn = k.key === "ArrowDown"; if (!up && !dn) return; k.preventDefault(); k.stopPropagation(); const n = up ? li.previousElementSibling : li.nextElementSibling; if (n) { up ? n.before(li) : n.after(li); grip.focus(); commit(); } };
  grip.onpointerdown = p => {
    grip.setPointerCapture(p.pointerId); li.classList.add("drag"); let y0 = p.clientY;
    grip.onpointermove = m => {
      const n = li.nextElementSibling as HTMLElement | null, q = li.previousElementSibling as HTMLElement | null; let dy = m.clientY - y0;
      if (n && dy > n.offsetHeight / 2) { y0 += n.offsetHeight; n.after(li); } else if (q && dy < -q.offsetHeight / 2) { y0 -= q.offsetHeight; q.before(li); }
      li.style.transform = `translateY(${m.clientY - y0}px)`; const b = ol.getBoundingClientRect(); if (m.clientY > b.bottom - 50) ol.scrollTop += 8; else if (m.clientY < b.top + 50) ol.scrollTop -= 8;
    };
    grip.onpointerup = grip.onpointercancel = () => { grip.onpointermove = grip.onpointerup = grip.onpointercancel = null; li.classList.remove("drag"); li.style.transform = ""; commit(); };
  };
}

// ---------- keyboards and Bluetooth page-turn pedals ----------
addEventListener("keydown", k => {
  if ($<HTMLDialogElement>("#edit").open || k.metaKey || k.ctrlKey || k.altKey) return;
  const key = k.key, n = +key;
  if (["ArrowRight", "ArrowDown", "PageDown"].includes(key)) step(1); else if (["ArrowLeft", "ArrowUp", "PageUp"].includes(key)) step(-1);
  else if (key === "b" || key === "B" || key === ".") { if (!k.repeat) setBlack(!black); } else if (n >= 1 && inSet()[n - 1]) go(inSet()[n - 1].id); else return;
  k.preventDefault();
});
on("info", i => { info = i; top(); }); on("step", ({ by }) => step(by));

(async () => {
  info = await native("info"); document.body.classList.add(info.platform);
  try { const j = (await native("load")).json; if (j) s = { ...s, ...JSON.parse(j) }; } catch (e) { console.error("saved set unreadable", e); }
  adopt((await native("list")).loops); top(); set(); controls(); $("#edit").addEventListener("close", set); if (s.live) go(s.live, 0);
})();
