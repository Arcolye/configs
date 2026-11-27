// The ctrl-tab popup, opened by the recent-tabs mod with props
// { order: tab ids, most recent first; at: the highlighted one; row: px }.
// While ctrl is held, tab / shift-tab ("recent-tabs-switcher.next" / ".prev"
// in keys.json's mod:recent-tabs-switcher section) and ↑/↓ move the
// highlight; letting go of ctrl, Enter or a click shows that tab. Esc leaves.

import { View, div, svg, image } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { spaces, panes, props, run, closeOverlay, nextCommand, theme, setShared } from "herdr";

const SHOWN = 12;

export default class RecentTabsSwitcher extends View {
  init(_props, cx) {
    this.at = props()?.at ?? 1;
    this.done = false;
    this.handle = cx.focus_handle();
    this.handle.focus();
    // Lets recent-tabs forward ctrl-tab here if the mod: key section doesn't reach us.
    setShared("recent-tabs.switcher", true);
    cx.spawn(async (cx) => {
      for (;;) {
        const c = await nextCommand();
        if (c === "next") this.move(1);
        else if (c === "prev") this.move(-1);
        cx.notify();
      }
    });
  }

  close() {
    setShared("recent-tabs.switcher", false);
  }

  tabs() {
    const space = spaces().find((p) => p.active);
    const byId = new Map((space?.tabs ?? []).map((t) => [t.id, t]));
    return (props()?.order ?? []).map((id) => byId.get(id)).filter(Boolean);
  }

  move(by) {
    const n = this.tabs().length;
    if (n) this.at = (this.at + by + n) % n;
  }

  finish(go) {
    if (this.done) return;
    this.done = true;
    const tab = this.tabs()[this.at];
    closeOverlay(props().overlay);
    if (go && tab && !tab.active) run("tab.select", { id: tab.id });
  }

  render() {
    const t = theme();
    const tabs = this.tabs();
    if (this.at >= tabs.length) this.at = Math.max(0, tabs.length - 1);
    const row = props()?.row ?? 34;
    const first = Math.max(0, Math.min(this.at - SHOWN + 1, tabs.length - SHOWN));
    const item = (c, i) => {
      const mine = panes().filter((p) => p.tab === c.id);
      const lead = mine.find((p) => p.program?.agent) ?? mine[0];
      const program = lead?.program;
      const name = c.named ? c.name : program?.name ?? "Terminal";
      const detail = lead?.title && lead.title !== name ? lead.title : "";
      const on = i === this.at;
      return h_flex().id(`rt-${c.id}`).h(row).px(10).gap(9).items_center().rounded(7).cursor_pointer()
        .when(on, (el) => el.bg(t.selected))
        .hover((s) => s.bg(on ? t.selected : t.hover))
        .on_click(() => { this.at = i; this.finish(true); })
        .child(div().w(16).flex_none().text_size(11).text_color(t.dim).child(String(c.index)))
        .child(program?.icon
          ? (program.tint ? svg(program.icon).size(14).flex_none().text_color(t.muted) : image(program.icon).size(14).flex_none())
          : div().w(14).flex_none())
        .child(div().flex_none().max_w(170).truncate().text_color(on ? t.foreground : t.muted).when(c.active, (d) => d.font_semibold()).child(name))
        .child(div().flex_1().min_w(0).truncate().text_size(11.5).text_color(t.dim).child(detail))
        .when(c.status === "working", (el) => el.child(svg("mods/workspace-chrome/spinner.svg").size(12).flex_none().text_color(t.working).spin(900)))
        .when(c.status === "blocked" || c.status === "done", (el) => el.child(div().size(6).flex_none().rounded(3).bg(t[c.status])));
    };
    return v_flex().id("recent-tabs").track_focus(this.handle).size_full().p(8).gap(2).bg(t.popover).text_size(13)
      .on_modifiers_changed((e) => { if (!e.modifiers.control) this.finish(true); })
      .on_key_down((e, cx) => {
        const k = e.key;
        if (k === "escape") this.finish(false);
        else if (k === "enter") this.finish(true);
        else if (k === "down") this.move(1);
        else if (k === "up") this.move(-1);
        else return;
        cx.stop_propagation();
        cx.notify();
      })
      .child(div().px(10).pt(4).pb(6).text_size(11).font_semibold().text_color(t.dim).child("Recent tabs"))
      .children(tabs.slice(first, first + SHOWN).map((c, i) => item(c, first + i)));
  }
}
