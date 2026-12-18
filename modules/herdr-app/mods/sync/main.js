// 今の tab の全ての端末に、押した key を同時に送る (tmux の synchronize-panes に当たる)
// 端末に直接打った key は mod から横取りできないので、popup で keyboard を預かり、押された key を terminal.send_key で配る
// 送り先は key を押すたびに数え直す。途中で split した pane や、移った先の tab の端末にも届く
// key は Esc も含めて全て端末へ送るので、閉じる操作は開いた key (ctrl-space shift-y) をもう一度押す事だけにする
// keys.json の global に割り当てた key は app が先に使うので、端末へは届かない
import { View, div } from "gpui-kit";
import { h_flex } from "gpui-base";
import { focused, panes, run, notify, props, closeOverlay, theme, appHome, readTextFile, checking } from "herdr";

const MODIFIERS = { ctrl: "ctrl", alt: "alt", shift: "shift", cmd: "cmd", super: "cmd", win: "cmd", fn: "fn" };
const NAMED = { 0x00: "ctrl-space", 0x09: "tab", 0x0d: "enter", 0x1b: "escape", 0x7f: "backspace" };

// "shift-ctrl-c" と "ctrl-shift-c" を同じ文字列にする。key の "-" は "ctrl--" と書かれる
function normalize(keystroke) {
  const mods = [];
  let rest = keystroke, m;
  while ((m = /^([a-z]+)-(.+)$/.exec(rest)) && MODIFIERS[m[1]]) { mods.push(MODIFIERS[m[1]]); rest = m[2]; }
  return [...mods.sort(), rest].join("-");
}

// keys.json の send: の文字を terminal.send_key の key 名にする。読み替えられない物は null
// 例: "\u0017" → "ctrl-w"、"\u001bb" → "alt-b"、"\u001bB" → "alt-shift-b"
function keyOfText(text) {
  if (text.length === 2 && text[0] === "\x1b" && /^[!-~]$/.test(text[1])) {
    return /^[A-Z]$/.test(text[1]) ? `alt-shift-${text[1].toLowerCase()}` : `alt-${text[1]}`;
  }
  if (text.length !== 1) return null;
  const c = text.charCodeAt(0);
  if (NAMED[c]) return NAMED[c];
  if (c < 0x20) return `ctrl-${String.fromCharCode(c + 0x40).toLowerCase()}`;
  return /^[!-~]$/.test(text) ? text : null;
}

// keys.json の terminal の割り当ては、端末に focus がある時だけ効き、popup が keyboard を持つ間は効かない
// 端末に直接打った時と同じ物が届くよう、send: は送る文字に読み替え、app の command に割り当てた key は送らない (null)
function terminalBindings(text) {
  const map = new Map();
  let section;
  try { section = JSON.parse(text ?? "{}").terminal ?? {}; } catch { return map; }
  for (const [keystroke, action] of Object.entries(section)) {
    if (action === "terminal") continue;
    const isSend = typeof action === "string" && action.startsWith("send:");
    const key = isSend ? keyOfText(action.slice(5)) : null;
    // 読み替えられない send: は、押した key のまま送る
    if (isSend && key === null) continue;
    map.set(normalize(keystroke), key);
  }
  return map;
}

export default class Sync extends View {
  init(_props, cx) {
    this.handle = cx.focus_handle();
    this.handle.focus();
    this.bound = new Map();
    // 送れなかった文字。次に key を送るまで bar に出す
    this.note = null;
    // herdr-app check には tab も overlay も無い
    if (!focused()?.tab && !checking()) {
      notify({ title: "Sync", body: "No tab", level: "error" });
      closeOverlay(props().overlay);
      return;
    }
    cx.spawn(async () => { this.bound = terminalBindings(await readTextFile(`${appHome()}/keys.json`)); });
    // Esc は app が key context の Overlay で overlay.close に束ねていて、on_key_down に届く前に popup を閉じる。より深い key context に束ねた action で先に受ける
    // herdr は keys を読み直すたびに全ての束ねを消すので、開くたびに束ね直す。render の中では束ねられない
    try { cx.bind_keys([{ keystroke: "escape", action: "sync_escape", context: "SyncPopup" }]); } catch {}
  }

  targets() {
    const tab = focused()?.tab;
    return [...new Set(panes().filter(p => p.tab === tab && p.terminal).map(p => p.terminal))];
  }

  // 送らない key は null
  // terminal.send_key は ASCII の外の文字 (é、あ) を key 名として受け付けない
  keyOf(e) {
    const bound = this.bound.get(normalize(e.keystroke));
    if (bound !== undefined) return bound;
    const m = e.modifiers ?? {};
    if (m.platform) return null;
    const c = e.key_char;
    if (c && !m.control && !m.alt) {
      if (/^[ -~]$/.test(c)) return c === " " ? "space" : c;
      if (/^\P{Cc}+$/u.test(c)) { this.note = c; return null; }
    }
    return e.keystroke;
  }

  send(key, cx) {
    if (key) {
      this.note = null;
      for (const terminal of this.targets()) {
        try { run("terminal.send_key", { keys: key, terminal }); } catch {}
      }
    }
    cx.notify();
  }

  render() {
    const t = theme();
    const count = this.targets().length;
    return h_flex()
      .id("sync")
      .key_context("SyncPopup")
      .on_action("sync_escape", (_e, cx) => this.send("escape", cx))
      .track_focus(this.handle)
      .on_key_down((e, cx) => { cx.stop_propagation(); this.send(this.keyOf(e), cx); })
      .w_full()
      .h(30)
      .px(12)
      .gap(10)
      .items_center()
      .bg(t.popover)
      .text_size(12)
      .child(div().font_semibold().text_color(t.accent).child("SYNC"))
      .child(div().text_color(t.foreground).child(`${count} ${count === 1 ? "pane" : "panes"}`))
      .child(div().flex_1())
      .when(this.note !== null, el => el.child(div().text_color(t.blocked).child(`can't send ${this.note}`)))
      .child(div().text_color(t.dim).child("ctrl-space Y quit"));
  }
}
