import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Ui

// The bar's widgets, shown in a card to the left of the stock menu card.
// Opening a widget's panel swaps it into the column's place: the column
// fades out while the panel is open and back in when it closes.
//
// The swap is done by geometry, not by hosting the panel. KeyboardPanel
// treats the icon's window as a right-edge bar and puts the panel's right
// edge just left of that window (screen width - window width - its gap).
// So this window starts at the column's left edge and is sized to put that
// edge exactly on the column's right edge: a 380 wide panel, the width most
// panels use and the column's own, covers the column exactly. Wider panels
// (clock, weather) extend further left. Vertically, panels normally centre
// on their icon; every panel here is switched to KeyboardPanel's
// centerOnBar, which clock and weather already use, so all of them centre
// on the screen, level with the menu card and the column.
PanelWindow {
  id: column

  property var menu: null
  property var menuPanel: null
  property var menuCard: null
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var barWidgetRegistry: null

  readonly property int columnWidth: Style.space(380)
  readonly property int gap: Style.space(10)
  readonly property bool shown: !!menu && !!menuPanel && !!menuCard
    && menuPanel.visible && menu.mode === "menu"
  // The menu's window is recreated on every open and starts at zero width
  // until Hyprland configures it full-screen; placing the column from that
  // made it map at a transient width and jump into place over a few frames.
  readonly property bool geometryReady: !!menuPanel && !!menuCard && !!screen
    && menuPanel.width === screen.width && menuCard.width > 0
  readonly property bool ready: shown && geometryReady
  // Layer surfaces on the same layer stack in map order, so the column must
  // map after the menu's full-screen window or that window's scrim covers it
  // and takes its clicks. Deferred a turn past the menu being ready.
  property bool mapped: false
  readonly property real columnLeft: menuCard ? menuCard.x - gap - columnWidth : 0
  readonly property real columnRight: columnLeft + columnWidth
  // KeyboardPanel's default gap between its anchor window and the panel.
  readonly property int panelGap: Style.gapsOut
  // Never narrower than the column itself; on a screen too narrow for the
  // alignment, panels then sit a little left of the column instead.
  readonly property int windowWidth: Math.max(columnWidth,
    Math.round((screen ? screen.width : 0) - columnRight - panelGap))

  // True while a widget's panel stands in for the column. The tray is left
  // out: its drawer and menus are small popups hung off its visible icons.
  readonly property bool swapped: !!host.activePopout && host.activePopout.moduleName !== "omarchy.tray"

  // Read from shell.json directly rather than the host's barConfig handle,
  // which the host revokes on every config change. A half-written or
  // invalid file keeps the last good layout.
  property var layoutConfig: ({})

  FileView {
    id: shellConfigFile
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: column.applyShellConfig(text())
    onLoadFailed: defaultConfigFile.reload()
  }

  FileView {
    id: defaultConfigFile
    path: column.omarchyPath + "/config/omarchy/shell.json"
    blockLoading: false
    printErrors: false
    onLoaded: column.applyShellConfig(text())
  }

  function applyShellConfig(text) {
    try {
      var config = JSON.parse(text)
      if (config && config.bar && config.bar.layout) layoutConfig = config.bar.layout
    } catch (e) {}
  }

  // Widget components by id, kept when the host revokes the registry handle
  // so widgets already in the column stay put. Refreshed from the registry
  // whenever a live one is present.
  property var widgetCache: ({})
  // Set just before this instance is replaced, so widgets are torn down
  // while the host and everything they call into is still alive.
  property bool released: false
  function releaseWidgets() { released = true }

  function refreshWidgetCache() {
    var live = barWidgetRegistry ? barWidgetRegistry.widgets : null
    if (!live) return
    var next = ({})
    for (var id in widgetCache) next[id] = widgetCache[id]
    for (var liveId in live) if (live[liveId] && live[liveId].component) next[liveId] = live[liveId]
    widgetCache = next
  }

  onBarWidgetRegistryChanged: refreshWidgetCache()
  Connections {
    target: column.barWidgetRegistry
    ignoreUnknownSignals: true
    function onWidgetsChanged() { column.refreshWidgetCache() }
  }

  readonly property var focusedScreen: {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++) if (screens[i].name === name) return screens[i]
    return screens.length > 0 ? screens[0] : null
  }

  // Pulled out of the bar order into the header; everything else in the bar
  // layout lands in the widget grid, in bar order, so a widget added to the
  // bar shows up here too.
  readonly property var heroIds: ["omarchy.clock", "omarchy.weather", "omarchy.workspaces"]
  readonly property var skippedIds: ["omarchy.menu", "omarchy.spacer"]
  readonly property var gridIds: {
    var ids = []
    var sections = ["left", "center", "right"]
    for (var s = 0; s < sections.length; s++) {
      var entries = layoutConfig[sections[s]] || []
      for (var i = 0; i < entries.length; i++) {
        var id = typeof entries[i] === "string" ? entries[i] : (entries[i] && entries[i].id)
        if (!id || heroIds.indexOf(id) !== -1 || skippedIds.indexOf(id) !== -1 || ids.indexOf(id) !== -1) continue
        ids.push(id)
      }
    }
    return ids
  }

  function entrySettings(id) {
    for (var section in layoutConfig) {
      var entries = layoutConfig[section] || []
      for (var i = 0; i < entries.length; i++) {
        var entry = entries[i]
        if (entry === id || (entry && entry.id === id)) return typeof entry === "object" ? entry : ({ id: id })
      }
    }
    return ({ id: id })
  }

  screen: focusedScreen
  visible: mapped
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; bottom: true; left: true }
  margins.left: Math.max(0, Math.round(columnLeft))
  implicitWidth: windowWidth
  // No input while swapped out; the panel's own overlay handles dismissal.
  mask: Region { item: column.swapped ? null : card }

  WlrLayershell.namespace: "sahv-menu-column"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  onReadyChanged: {
    if (ready) Qt.callLater(function() { column.mapped = column.ready })
    else column.mapped = false
  }
  onShownChanged: if (!shown) host.closeActivePopout()

  // An Exclusive layer surface receives every pointer event on Hyprland, so
  // while the column is up the stock menu drops to OnDemand. It still takes
  // keyboard focus when it maps; clicks can now reach the column and the
  // panels it opens.
  Binding {
    target: column.menuPanel
    property: "WlrLayershell.keyboardFocus"
    value: column.primingMenuFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    when: !!column.menuPanel && !!column.menu && column.menu.mode === "menu"
  }

  // OnDemand focus is granted when the menu maps, but never handed back:
  // a panel takes the keyboard while open and, once closed, Hyprland gives
  // it to the window behind; clicking a column widget does the same, since
  // the column never takes the keyboard. So whenever the open menu is left
  // without focus and nothing of the column's is showing, re-take it the
  // way KeyboardPanel does: Exclusive for a moment, then back to OnDemand.
  // Not while a panel or tray popup is up, which needs the keyboard itself.
  property bool primingMenuFocus: false

  function ensureMenuFocus() {
    if (!mapped || host.activePopout || menuFocusProbe.menuActive || primingMenuFocus) return
    primingMenuFocus = true
    menuFocusPrimeTimer.restart()
  }

  Timer {
    id: menuFocusPrimeTimer
    interval: 75
    onTriggered: column.primingMenuFocus = false
  }

  // Lives in the stock menu's window so Window.active tracks whether that
  // window holds the keyboard.
  Item {
    id: menuFocusProbe
    parent: column.menuPanel ? column.menuPanel.contentItem : null
    visible: false
    readonly property bool menuActive: Window.active
    onMenuActiveChanged: if (!menuActive) Qt.callLater(column.ensureMenuFocus)
  }

  Connections {
    target: host
    function onActivePopoutChanged() { if (!host.activePopout) Qt.callLater(column.ensureMenuFocus) }
  }

  BorderSurface {
    id: card
    x: 0
    y: column.menuCard ? column.menuCard.y : 0
    width: column.columnWidth
    // Matches the menu card so the two read as a pair; grows past it only if
    // the widgets need more room than a short (filtered) menu leaves.
    height: Math.max(content.implicitHeight + contentTopInset + contentBottomInset,
      column.menuCard ? column.menuCard.height : 0)
    color: Color.menu.background
    borderSpec: Border.surfaceSpec("menu", "border", Color.menu.border, Math.max(1, Style.space(2)))
    padding: Style.spacing.panelPadding
    radius: Style.cornerRadius
    // Same 140ms as KeyboardPanel's own fade, so the two cross-fade.
    opacity: column.swapped ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Column {
      id: content
      x: card.contentLeftInset
      y: card.contentTopInset
      width: card.width - card.contentLeftInset - card.contentRightInset
      spacing: Style.spacing.xl

      Item {
        width: parent.width
        height: Math.max(clockSlot.height, weatherSlot.height)

        WidgetSlot { id: clockSlot; widgetId: "omarchy.clock"; zoom: 2.0; anchors.left: parent.left }
        WidgetSlot {
          id: weatherSlot
          widgetId: "omarchy.weather"
          zoom: 1.5
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Text {
        text: Qt.formatDate(clock.date, "dddd, MMMM d")
        color: Color.menu.text
        opacity: 0.6
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        leftPadding: Style.space(7)
      }

      WidgetSlot { widgetId: "omarchy.workspaces"; zoom: 1.4 }

      PanelSeparator { foreground: Color.menu.text }

      Flow {
        width: parent.width
        spacing: Style.space(2)

        Repeater {
          model: column.gridIds
          WidgetSlot { required property string modelData; widgetId: modelData; zoom: 1.4 }
        }
      }
    }
  }

  SystemClock { id: clock; precision: SystemClock.Minutes }

  // Widgets ask the host for tooltips; the real bar draws them in its own
  // window, so the column draws its own bubble under the hovered button.
  BorderSurface {
    id: tooltipBubble
    readonly property var target: host.tooltipShown ? host.tooltipTarget : null
    readonly property point targetPos: {
      if (!target) return Qt.point(0, 0)
      var topLeft = target.mapToItem(column.contentItem, 0, 0)
      var bottomRight = target.mapToItem(column.contentItem, target.width, target.height)
      return Qt.point((topLeft.x + bottomRight.x) / 2, bottomRight.y)
    }
    visible: target !== null
    z: 100
    x: Math.max(0, Math.round(targetPos.x - width / 2))
    y: Math.round(targetPos.y + Style.space(6))
    width: tooltipLabel.implicitWidth + 20
    height: tooltipLabel.implicitHeight + 14
    color: Color.tooltip.background
    borderSpec: Border.surfaceSpec("tooltip", "border", Color.tooltip.border, 1)
    radius: Style.cornerRadius

    Text {
      id: tooltipLabel
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: host.tooltipText
      color: Color.tooltip.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
  }

  BarHost {
    id: host
    layoutConfig: column.layoutConfig
  }

  // Panels declare their KeyboardPanel at the top level of the widget.
  function centerPanelOf(widget) {
    var data = widget.data || []
    for (var i = 0; i < data.length; i++) {
      var obj = data[i]
      if (obj && "centerOnBar" in obj && "cardOrigin" in obj) obj.centerOnBar = true
    }
  }

  // Loads one bar widget component and hands it this column's bar host.
  // The widget keeps its bar size and is scaled by `zoom`; the wrapper takes
  // the scaled size so positioners lay it out correctly, and popups still
  // anchor to the right spot since they map through the scale.
  component WidgetSlot: Item {
    id: slot

    required property string widgetId
    property real zoom: 1.0
    readonly property var registration: column.widgetCache[widgetId] || null
    readonly property var component: registration && !column.released ? registration.component : null
    property var widget: null
    readonly property bool panelOpen: !!widget && host.activePopout === widget

    // Sized from the widget's own visibility (widgets like system-update
    // hide themselves when idle). The slot itself must stay visible: an
    // item's visible includes its parents', so tying the two would hide both.
    width: widget && widget.visible ? Math.ceil(widget.implicitWidth * zoom) : 0
    height: widget && widget.visible ? Math.ceil(widget.implicitHeight * zoom) : 0

    // Created by hand rather than through a Loader so the bar host is an
    // initial property: widgets bind to bar.* while constructing and would
    // otherwise evaluate against a null bar first.
    function build() {
      teardown()
      if (!component) return
      widget = component.createObject(holder, {
        bar: host,
        moduleName: widgetId,
        settings: column.entrySettings(widgetId)
      })
      if (!widget) return
      host.registerWidget(widgetId, widget)
      column.centerPanelOf(widget)
    }

    function teardown() {
      if (!widget) return
      host.unregisterWidget(widgetId, widget)
      widget.destroy()
      widget = null
    }

    onComponentChanged: build()
    Component.onCompleted: build()
    Component.onDestruction: teardown()

    Binding {
      target: slot.widget
      property: "settings"
      value: column.entrySettings(slot.widgetId)
      when: !!slot.widget
    }

    Item {
      id: holder
      scale: slot.zoom
      transformOrigin: Item.TopLeft
      width: slot.widget ? slot.widget.implicitWidth : 0
      height: slot.widget ? slot.widget.implicitHeight : 0
    }

    // Same accent mark the bar puts under a widget whose panel is open.
    Rectangle {
      visible: opacity > 0
      opacity: slot.panelOpen ? 0.9 : 0
      color: Color.accent
      width: Math.round(slot.width * 0.55)
      height: Style.space(2)
      radius: height / 2
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }
  }
}
