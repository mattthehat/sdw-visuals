/** The one door between the interface and whichever native app it is running in. */
export type Loop = { id: string; name: string; file: string; imported?: boolean; poster?: string; focus?: [number, number] };
export type Info = { platform: "mac" | "ios" | "android" | "web"; external: boolean; screen: string; showing: boolean };
type Methods = {
  info: [void, Info]; list: [void, { loops: Loop[] }]; load: [void, { json: string | null }]; save: [{ json: string }, void];
  play: [{ id: string; fade: number; rate: number }, void]; black: [{ on: boolean; fade: number }, void]; show: [{ on: boolean }, Info];
  importLoops: [void, { loops: Loop[]; added: number }]; remove: [{ id: string }, { loops: Loop[] }];
};
type Events = { info: Info; step: { by: number } };
declare global {
  interface Window { webkit?: any; StageAndroid?: { call(id: number, method: string, json: string): void }; stageReply?: (id: number, ok: boolean, json: string) => void; stageEvent?: (name: string, data: unknown) => void }
}
const heard: { [K in keyof Events]?: (d: Events[K]) => void } = {};
export const on = <K extends keyof Events>(k: K, f: (d: Events[K]) => void) => { (heard as any)[k] = f; };
window.stageEvent = (n, d) => (heard as any)[n]?.(d);

const waiting = new Map<number, { ok: (v: any) => void; no: (e: Error) => void }>(); let seq = 0;
window.stageReply = (id, ok, json) => { const w = waiting.get(id); waiting.delete(id); const v = json ? JSON.parse(json) : undefined; ok ? w?.ok(v) : w?.no(new Error(v)); };

export function native<K extends keyof Methods>(method: K, ...a: Methods[K][0] extends void ? [] : [Methods[K][0]]): Promise<Methods[K][1]> {
  const args = a[0] ?? {};
  if (window.webkit?.messageHandlers?.stage) return window.webkit.messageHandlers.stage.postMessage({ method, args });
  if (window.StageAndroid) return new Promise((ok, no) => { waiting.set(++seq, { ok, no }); window.StageAndroid!.call(seq, method, JSON.stringify(args)); });
  return (web as any)[method](args);
}

/** Plain-browser stand-in: enough to try the whole interface on a desk. */
const web = {
  showing: false, stage: null as HTMLElement | null, state: { id: "", rate: 1, black: false }, loops: [] as Loop[],
  async info(): Promise<Info> { return { platform: "web", external: false, screen: "", showing: this.showing }; },
  async list() { if (!this.loops.length) this.loops = (window as any).LOOPS ?? await (await fetch("../loops/loops.json")).json(); return { loops: this.loops }; },
  async load() { return { json: localStorage.getItem("sdw") }; },
  async save({ json }: { json: string }) { localStorage.setItem("sdw", json); },
  async play(p: { id: string; fade: number; rate: number }) { const same = this.state.id === p.id; Object.assign(this.state, p); if (this.stage) same ? this.stage.querySelectorAll("video").forEach(v => v.playbackRate = p.rate) : this.deck(p.fade); },
  async black({ on, fade }: { on: boolean; fade: number }) { this.state.black = on; if (this.stage) { this.stage.style.transition = `filter ${fade}s linear`; this.stage.style.filter = on ? "brightness(0)" : ""; } },
  deck(fade: number) {
    const l = this.loops.find(x => x.id === this.state.id); if (!l || !this.stage) return; const v = document.createElement("video");
    Object.assign(v, { src: `../loops/${l.file}`, muted: true, loop: true, playsInline: true, playbackRate: this.state.rate }); v.style.opacity = "0"; this.stage.append(v);
    v.play().then(() => v.animate({ opacity: [0, 1] }, { duration: fade * 1000, fill: "forwards" }).finished).then(() => { while (v.previousElementSibling) v.previousElementSibling.remove(); });
  },
  async show({ on }: { on: boolean }) {
    this.showing = on; this.stage?.remove(); this.stage = null;
    if (on) { this.stage = Object.assign(document.createElement("div"), { id: "webstage" }); this.stage.onclick = () => this.show({ on: false }).then(i => window.stageEvent!("info", i)); document.body.append(this.stage); this.deck(0); this.black({ on: this.state.black, fade: 0 }); }
    return this.info();
  },
  async importLoops() { return { loops: this.loops, added: 0 }; },
  async remove({ id }: { id: string }) { this.loops = this.loops.filter(l => l.id !== id); return { loops: this.loops }; },
};
