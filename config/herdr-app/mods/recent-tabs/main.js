// Remembers the order you used tabs in, and on ctrl-tab / ctrl-shift-tab
// ("recent-tabs.next" / "recent-tabs.prev") opens the recent-tabs-switcher
// popup over the shown space's tabs, most recent first. Tabs you haven't
// been to since Herdr started follow in tab order after the current one, so
// with no history it cycles like tab.next. Lives in an invisible kept window
// (mod.json) so it sees every tab change; history is in memory only.

import { View, div } from "gpui-kit";
import { spaces, focused, nextCommand, openOverlay, run, shared, setShared } from "herdr";

const ROW = 34;

export default class RecentTabs extends View {
  init(_props, cx) {
    this.recent = []; // tab ids, most recent first
    setShared("recent-tabs.switcher", false);
    cx.spawn(async (cx) => {
      for (;;) {
        const c = await nextCommand();
        if (c === "next" || c === "prev") this.open(c);
      }
    });
  }

  order() {
    const space = spaces().find((p) => p.active);
    const tabs = (space?.tabs ?? []).filter((t) => !t.settled || t.active);
    const cur = tabs.findIndex((t) => t.active);
    if (cur < 0) return [];
    const ids = new Set(tabs.map((t) => t.id));
    const seen = this.recent.filter((id) => ids.has(id) && id !== tabs[cur].id);
    const rest = [...tabs.slice(cur + 1), ...tabs.slice(0, cur)].map((t) => t.id).filter((id) => !seen.includes(id));
    return [tabs[cur].id, ...seen, ...rest];
  }

  open(dir) {
    if (shared("recent-tabs.switcher")) return run(`recent-tabs-switcher.${dir}`);
    const order = this.order();
    if (order.length < 2) return;
    const all = new Set(spaces().flatMap((p) => p.tabs.map((t) => t.id)));
    this.recent = this.recent.filter((id) => all.has(id));
    openOverlay({
      mod: "recent-tabs-switcher",
      kind: "popup",
      at: "top",
      offset: 80,
      width: 420,
      height: Math.min(order.length, 12) * ROW + 52,
      props: { order, at: dir === "next" ? 1 : order.length - 1, row: ROW },
    });
  }

  render() {
    const tab = focused()?.tab;
    if (tab && this.recent[0] !== tab) this.recent = [tab, ...this.recent.filter((id) => id !== tab)];
    return div();
  }
}
