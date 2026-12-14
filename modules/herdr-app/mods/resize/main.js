// focus している pane の境目を keyboard で動かす (TUI の herdr の resize mode に当たる)
// app には pane.resize の command だけがあるので、popup で keyboard を預かり、押された key をそれに読み替える
import { View, div } from "gpui-kit";
import { h_flex } from "gpui-base";
import { focused, run, notify, props, closeOverlay, theme } from "herdr";

const DIRECTIONS = {
  h: "left", j: "down", k: "up", l: "right",
  left: "left", down: "down", up: "up", right: "right",
};
// pane.resize の既定の px と同じ。shift を押すとその BIG 倍動かす
const STEP = 40;
const BIG = 3;

export default class Resize extends View {
  init(_props, cx) {
    this.handle = cx.focus_handle();
    this.handle.focus();
    // popup が focus を持つ間も、動かす pane は開いた時に focus していた物に固定する
    this.pane = focused()?.pane;
    if (!this.pane) {
      notify({ title: "Resize", body: "No focused pane", level: "error" });
      closeOverlay(props().overlay);
    }
  }

  key(e, cx) {
    const m = e.modifiers ?? {};
    // shift を押した文字 (H) は key_char に入る。矢印は key のまま来る
    const k = e.key_char ?? e.key ?? "";
    const direction = DIRECTIONS[k.toLowerCase()];
    if (direction && !m.control && !m.alt) {
      const big = m.shift || k !== k.toLowerCase();
      run("pane.resize", { direction, pane: this.pane, px: big ? STEP * BIG : STEP });
    } else if (k === "escape" || k === "enter" || k === "q") closeOverlay(props().overlay);
    // 他の key も端末へは流さない
    cx.stop_propagation();
  }

  render() {
    const t = theme();
    return h_flex()
      .id("resize")
      .track_focus(this.handle)
      .on_key_down((e, cx) => this.key(e, cx))
      .w_full()
      .h(30)
      .px(12)
      .gap(10)
      .items_center()
      .bg(t.popover)
      .text_size(12)
      .child(div().font_semibold().text_color(t.accent).child("RESIZE"))
      .child(div().flex_1())
      .child(div().text_color(t.dim).child(`hjkl ${STEP}px · HJKL ${STEP * BIG}px · q quit`));
  }
}
