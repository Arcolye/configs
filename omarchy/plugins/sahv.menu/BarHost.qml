import QtQuick
import Quickshell
import qs.Commons

// Stands in for the bar host that widgets normally receive, so the stock
// widgets can run inside the menu's status column. Position "right" makes
// every panel open to the left of its icon: KeyboardPanel and PopupCard both
// place popups on the side opposite the bar edge.
QtObject {
  id: host

  property var layoutConfig: ({})

  property string position: "right"
  readonly property bool vertical: false
  readonly property int barSize: Style.bar.sizeHorizontal
  property string fontFamily: Style.font.family
  property color foreground: Color.menu.text
  property color barForeground: Color.menu.text
  property color background: Color.menu.background
  property color urgent: Color.bar.active
  property bool transparent: false
  property bool foregroundAnimationEnabled: true
  property bool centerSectionRevealHeld: false
  readonly property bool centerHoverRevealSuppressed: false

  property var activePopout: null
  property var clickTargets: []
  // id -> [widget items], so BarWidget.broadcast() and panels that look up
  // their own button find the instances living in this column.
  property var widgetsById: ({})

  // Widgets reach for bar.shell to summon the OSD, Wi-Fi QR and speedtest
  // overlays, or to toggle their own panel. The menu plugin's own shell only
  // lets it control itself, so this goes through the public shell IPC, and
  // toggles for widgets hosted here stay on the local instance instead of
  // opening the hidden bar's copy.
  property QtObject shell: QtObject {
    readonly property var appLibrary: null

    function ipc(verb, id, payloadJson) {
      Quickshell.execDetached(["omarchy-shell", "shell", verb, String(id || ""), String(payloadJson || "{}")])
      return true
    }

    function localWidget(id) {
      var items = host.moduleWidgets(id)
      return items.length > 0 ? items[0] : null
    }

    function summon(id, payloadJson) {
      var local = localWidget(id)
      if (local && typeof local.open === "function") { local.open(); return true }
      return ipc("summon", id, payloadJson)
    }

    function hide(id) {
      var local = localWidget(id)
      if (local && typeof local.close === "function") { local.close(); return true }
      Quickshell.execDetached(["omarchy-shell", "shell", "hide", String(id || "")])
      return true
    }

    function toggle(id, payloadJson) {
      var local = localWidget(id)
      if (local && typeof local.toggle === "function") { local.toggle(); return true }
      return ipc("toggle", id, payloadJson)
    }

    function isPluginOpen(id) {
      var local = localWidget(id)
      return !!(local && local.opened === true)
    }

    // Writes a widget's changed settings (clock format cycling, pinned tray
    // items) into its bar layout entry, the same shape the host shell writes.
    // tmp+mv like Omarchy's own writes, so the shell's watcher reloads it and
    // the real bar picks up the change too.
    function updateEntryInline(id, settings) {
      var key = String(id || "")
      if (!key) return false
      var entry = { id: key }
      for (var name in settings) if (name !== "id") entry[name] = settings[name]
      var script = 'f="$HOME/.config/omarchy/shell.json"; tmp=$(mktemp "$f.XXXXXX") && '
        + 'jq --arg id "$1" --argjson entry "$2" '
        + '\'(.bar.layout[]?[]? | select(type == "object" and .id == $id)) |= $entry\' "$f" >"$tmp" '
        + '&& mv "$tmp" "$f" || rm -f "$tmp"'
      Quickshell.execDetached(["bash", "-c", script, "bash", key, JSON.stringify(entry)])
      return true
    }
    function serviceFor(id) { return null }
    function firstPartyServiceFor(id) { return null }
  }

  function run(command) {
    if (command) Util.execDetached(command)
  }

  function requestPopout(owner) {
    if (activePopout === owner) return
    if (activePopout) {
      if ("closeForPopoutSwitch" in activePopout) activePopout.closeForPopoutSwitch()
      else if ("close" in activePopout) activePopout.close()
    }
    activePopout = owner
  }

  function releasePopout(owner) {
    if (activePopout === owner) activePopout = null
  }

  function closeActivePopout() {
    if (activePopout && "close" in activePopout) activePopout.close()
    activePopout = null
  }

  function registerClickTarget(target) {
    if (target && clickTargets.indexOf(target) === -1) clickTargets = clickTargets.concat([target])
  }

  function unregisterClickTarget(target) {
    clickTargets = clickTargets.filter(function(item) { return item !== target })
  }

  function targetBelongsToWindow(target, window) {
    return !!target && !!window && target.QsWindow.window === window
  }

  function registerWidget(id, item) {
    var next = ({})
    for (var key in widgetsById) next[key] = widgetsById[key]
    next[id] = (next[id] || []).concat([item])
    widgetsById = next
  }

  function unregisterWidget(id, item) {
    if (!widgetsById[id]) return
    var next = ({})
    for (var key in widgetsById) next[key] = widgetsById[key]
    next[id] = next[id].filter(function(existing) { return existing !== item })
    widgetsById = next
  }

  function moduleWidgets(id) {
    return widgetsById[String(id || "")] || []
  }

  function switchPanelFrom(owner, direction) { return false }
  function setCenterHoverRevealSuppressed(value) {}
  // Tooltip state for the column's bubble, with the bar's 400ms delay.
  property var tooltipTarget: null
  property string tooltipText: ""
  property bool tooltipShown: false

  property Timer tooltipTimer: Timer {
    interval: 400
    onTriggered: {
      if (host.tooltipTarget && host.tooltipTarget.tooltipHovered === true) host.tooltipShown = true
      else host.clearTooltip()
    }
  }

  function clearTooltip() {
    tooltipTimer.stop()
    tooltipTarget = null
    tooltipText = ""
    tooltipShown = false
  }

  function showTooltip(target, text) {
    clearTooltip()
    if (!target || !text) return
    tooltipTarget = target
    tooltipText = String(text)
    tooltipTimer.restart()
  }

  function hideTooltip(target) {
    if (tooltipTarget === target) clearTooltip()
  }
}
