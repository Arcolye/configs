import Quickshell
import Quickshell.Hyprland
import QtQuick

// Wraps the stock Omarchy menu so it keeps tracking upstream: Menu.qml is
// loaded straight from $OMARCHY_PATH and every call is forwarded to it. The
// manifest's clonedFrom makes the shell route omarchy.menu calls here, so
// SUPER+SPACE and every omarchy-menu caller land on this wrapper.
//
// The only reach into stock internals is locating the menu's window and
// card to sit the status column beside it. If upstream restructures that,
// the column just stays hidden and the menu keeps working.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  property var barWidgetRegistry: null

  readonly property var menu: stock.item
  readonly property bool opened: menu ? menu.opened === true : false

  property var menuPanel: null
  property var menuCard: null

  function open(payloadJson) {
    if (!menu) return
    menu.open(payloadJson)
    locateStockParts()
  }

  function close() { if (menu) menu.close() }
  function toggle() { opened ? close() : open('{"menu":"root"}') }
  function refresh() { return menu ? menu.refresh() : "ok" }
  function ping() { return "ok" }

  // The host revokes a third-party plugin's injected handles (shell, widget
  // registry) whenever shell.json changes, and never re-injects a kept menu.
  // So nothing here depends on them staying alive: the stock menu gets its
  // own app library, the column reads the bar layout from shell.json and
  // keeps the widget components it already has. After a revocation, a
  // rescan swaps in a freshly injected instance to pick up widgets added
  // since, but only once the menu is closed so nothing changes mid-use.
  property bool handlesRevoked: false
  onShellChanged: if (shell === null && menu) handlesRevoked = true
  onBarWidgetRegistryChanged: if (barWidgetRegistry === null && menu) handlesRevoked = true
  onHandlesRevokedChanged: refreshWhenClosed()
  onOpenedChanged: refreshWhenClosed()

  property bool refreshRequested: false
  function refreshWhenClosed() {
    if (!handlesRevoked || opened || refreshRequested) return
    refreshRequested = true
    refreshTimer.restart()
  }

  // Waits for the host to settle, and spaces rescans at least 10s apart:
  // each rescan replaces this instance, so this also bounds any loop.
  Timer {
    id: refreshTimer
    interval: 1000
    onTriggered: {
      if (columnLoader.item) columnLoader.item.releaseWidgets()
      rescanTimer.restart()
    }
  }

  Timer {
    id: rescanTimer
    interval: 250
    onTriggered: Quickshell.execDetached(["bash", "-c",
      'f="${XDG_RUNTIME_DIR:-/tmp}/sahv-menu-rescan"; '
      + 'last=$(stat -c %Y "$f" 2>/dev/null || echo 0); wait=$(( 10 - ($(date +%s) - last) )); '
      + '[ "$wait" -gt 0 ] && sleep "$wait"; '
      + 'touch "$f" && omarchy-shell shell rescanPlugins'])
  }

  // SUPER+SPACE is bound to this (hl.dsp.global("sahv:menu")) instead of
  // `omarchy-menu toggle`, which spends ~55ms spawning jq and a quickshell
  // IPC client before the shell even hears about the key press. Same
  // effect as the host's toggle: open at the root menu, or close.
  GlobalShortcut {
    appid: "sahv"
    name: "menu"
    description: "Toggle the Omarchy menu"
    onPressed: root.toggle()
  }

  // The stock menu reads only shell.appLibrary from its shell handle.
  QtObject {
    id: menuShell
    readonly property var appLibrary: appLibraryLoader.item
  }

  Loader {
    id: appLibraryLoader
    source: root.omarchyPath + "/shell/services/AppLibrary.qml"
  }

  function locateStockParts() {
    if (!menu) return
    if (!menuPanel) {
      var data = menu.data || []
      for (var i = 0; i < data.length; i++) {
        if (data[i] && "effectiveCardTop" in data[i]) { menuPanel = data[i]; break }
      }
    }
    if (menuPanel && !menuCard) {
      var children = menuPanel.contentItem ? menuPanel.contentItem.children : []
      for (var j = 0; j < children.length; j++) {
        if (children[j] && "contentTopInset" in children[j]) { menuCard = children[j]; break }
      }
      if (menuCard) {
        menuCard.anchors.horizontalCenterOffset = Qt.binding(function() {
          var column = columnLoader.item
          return column && column.shown ? Math.round((column.columnWidth + column.gap) / 2) : 0
        })
      }
    }
    if (!menuPanel || !menuCard) console.warn("sahv.menu: stock menu layout not found; status column disabled")
  }

  Loader {
    id: stock
    source: root.omarchyPath + "/shell/plugins/menu/Menu.qml"
    onLoaded: {
      item.omarchyPath = root.omarchyPath
      item.shell = menuShell
      item.manifest = Qt.binding(function() { return root.manifest })
      Qt.callLater(root.locateStockParts)
    }
  }

  // Loaded by URL rather than declared inline so an error in the column
  // costs only the column: the stock menu above keeps working without it.
  Loader {
    id: columnLoader
    source: Qt.resolvedUrl("StatusColumn.qml")
    onLoaded: {
      item.omarchyPath = root.omarchyPath
      item.menu = Qt.binding(function() { return root.menu })
      item.menuPanel = Qt.binding(function() { return root.menuPanel })
      item.menuCard = Qt.binding(function() { return root.menuCard })
      item.barWidgetRegistry = Qt.binding(function() { return root.barWidgetRegistry })
    }
  }
}
