// qmllint disable missing-property
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "ealecho.ohman"
  ipcTarget: "ealecho.ohman"

  readonly property var svc: root.bar && root.bar.shell
    ? root.bar.shell.firstPartyServiceFor(root.moduleName)
    : null

  property bool localShowMetrics: setting("showMetrics", false) === true || String(setting("showMetrics", false)) === "true"
  // Selected RGB zone target: "all" or HP zone id ("2"=Left, "1"=Mid, "0"=Right, "3"=WASD)
  property string rgbTarget: "all"

  // Keyboard navigation cursor state
  property bool cursorActive: false
  property string focusSection: "mode"
  property int selectedIndex: 0

  readonly property var modeOptions: [
    { value: "eco", label: "Eco", icon: "󰌪" },
    { value: "balanced", label: "Balanced", icon: "󰾅" },
    { value: "performance", label: "Perf", icon: "󰓅" },
    { value: "cool", label: "Cool", icon: "󰜗" }
  ]
  readonly property var fanOptions: [
    { value: "auto", label: "Auto" },
    { value: "manual", label: "Manual" },
    { value: "max", label: "Max Fan", icon: "󰈐" }
  ]
  readonly property var rgbZoneOptions: [
    { value: "all", label: "All" },
    { value: "2", label: "Left" },
    { value: "1", label: "Mid" },
    { value: "0", label: "Right" },
    { value: "3", label: "WASD" }
  ]
  readonly property var rgbIdleOptions: [
    { value: "0", label: "Off" },
    { value: "5", label: "5s" },
    { value: "15", label: "15s" },
    { value: "30", label: "30s" },
    { value: "60", label: "60s" }
  ]
  readonly property var gpuPowerOptions: [
    { value: "base", label: "Base" },
    { value: "boost", label: "Dynamic Boost" },
    { value: "custom", label: "Max TGP" }
  ]
  readonly property var gpuModeOptions: [
    { value: "hybrid", label: "Hybrid" },
    { value: "igpu", label: "iGPU Only" }
  ]

  function colorToHex6(c) {
    var s = String(c || "#FFFFFF").trim().replace(/^#/, "")
    if (s.length === 8) s = s.slice(2)
    if (s.length !== 6) return "#FFFFFF"
    return "#" + s.toUpperCase()
  }

  readonly property var colorPresets: [
    { name: "Theme", hex: root.colorToHex6(Commons.Color.accent) },
    { name: "OMEN", hex: "#E11D48" },
    { name: "Purple", hex: "#8C2BEE" },
    { name: "Cyan", hex: "#06B6D4" },
    { name: "Blue", hex: "#2563EB" },
    { name: "Emerald", hex: "#10B981" },
    { name: "Amber", hex: "#F59E0B" },
    { name: "Warm", hex: "#FFE4B5" },
    { name: "White", hex: "#FFFFFF" }
  ]

  readonly property var visibleSections: {
    if (!root.svc || !root.svc.connected) return []
    var list = ["mode", "fan"]
    if (root.svc.fanMode === "manual") list.push("fanSlider")
    if (root.svc.rgbAvailable) {
      list.push("rgbToggle")
      list.push("rgbZone")
      list.push("rgbPresets")
      if (root.svc.rgbOn) list.push("rgbSlider")
      list.push("rgbIdle")
    }
    list.push("gpuPower")
    if ((root.svc.gpuModesMask & 3) === 3) list.push("gpuMode")
    return list
  }

  function sectionCount(section) {
    if (section === "mode") return modeOptions.length
    if (section === "fan") return fanOptions.length
    if (section === "rgbZone") return rgbZoneOptions.length
    if (section === "rgbPresets") return colorPresets.length
    if (section === "rgbIdle") return rgbIdleOptions.length
    if (section === "gpuPower") return gpuPowerOptions.length
    if (section === "gpuMode") return gpuModeOptions.length
    return 0
  }

  function defaultIndexForSection(section) {
    if (!root.svc) return 0
    var i
    if (section === "mode") {
      for (i = 0; i < modeOptions.length; i++) if (modeOptions[i].value === root.svc.mode) return i
    } else if (section === "fan") {
      for (i = 0; i < fanOptions.length; i++) if (fanOptions[i].value === root.svc.fanMode) return i
    } else if (section === "rgbZone") {
      for (i = 0; i < rgbZoneOptions.length; i++) if (rgbZoneOptions[i].value === root.rgbTarget) return i
    } else if (section === "rgbIdle") {
      var curIdle = root.svc.rgbAutoOff ? String(root.svc.rgbIdleTimeout) : "0"
      for (i = 0; i < rgbIdleOptions.length; i++) if (rgbIdleOptions[i].value === curIdle) return i
    } else if (section === "gpuPower") {
      for (i = 0; i < gpuPowerOptions.length; i++) if (gpuPowerOptions[i].value === root.svc.gpuPowerPreset) return i
    } else if (section === "gpuMode") {
      var cur = root.svc.pendingGpuMode ? root.svc.pendingGpuMode : (root.svc.gpuMode === 3 ? "igpu" : "hybrid")
      for (i = 0; i < gpuModeOptions.length; i++) if (gpuModeOptions[i].value === cur) return i
    }
    return 0
  }

  function moveCursor(dx, dy) {
    var sections = root.visibleSections
    if (sections.length === 0) return
    if (!root.cursorActive) {
      root.cursorActive = true
      if (sections.indexOf(root.focusSection) < 0) root.focusSection = sections[0]
      root.selectedIndex = defaultIndexForSection(root.focusSection)
      return
    }
    if (dy !== 0) {
      var sIdx = sections.indexOf(root.focusSection)
      if (sIdx < 0) sIdx = 0
      var nextS = Math.max(0, Math.min(sections.length - 1, sIdx + dy))
      root.focusSection = sections[nextS]
      root.selectedIndex = defaultIndexForSection(root.focusSection)
      return
    }
    if (dx !== 0) {
      if (root.focusSection === "fanSlider" && root.svc) {
        var nextFan = root.svc.manualPct + (dx > 0 ? 5 : -5)
        if (dx > 0 && root.svc.manualPct === 0) nextFan = 35
        else if (dx < 0 && nextFan < 35) nextFan = 0
        nextFan = Math.max(0, Math.min(100, nextFan))
        root.svc.setFanMode("manual", nextFan)
        return
      }
      if (root.focusSection === "rgbSlider" && root.svc) {
        var nextLvl = Math.max(10, Math.min(100, root.svc.rgbLevel + (dx > 0 ? 10 : -10)))
        root.svc.setRgbPower(true, nextLvl)
        return
      }
      var cnt = sectionCount(root.focusSection)
      if (cnt > 0) {
        root.selectedIndex = Math.max(0, Math.min(cnt - 1, root.selectedIndex + dx))
      }
    }
  }

  function activateCursor() {
    if (!root.cursorActive || !root.svc || !root.svc.connected) return
    var sec = root.focusSection
    var idx = root.selectedIndex
    if (sec === "mode" && idx >= 0 && idx < modeOptions.length) {
      root.svc.setMode(modeOptions[idx].value)
    } else if (sec === "fan" && idx >= 0 && idx < fanOptions.length) {
      var fv = fanOptions[idx].value
      if (fv === "manual") root.svc.setFanMode("manual", root.svc.manualPct)
      else root.svc.setFanMode(fv)
    } else if (sec === "rgbToggle") {
      root.svc.setRgbPower(!root.svc.rgbOn)
    } else if (sec === "rgbZone" && idx >= 0 && idx < rgbZoneOptions.length) {
      root.rgbTarget = rgbZoneOptions[idx].value
    } else if (sec === "rgbPresets" && idx >= 0 && idx < colorPresets.length) {
      root.svc.setRgbColor(root.rgbTarget, colorPresets[idx].hex)
    } else if (sec === "rgbIdle" && idx >= 0 && idx < rgbIdleOptions.length) {
      root.svc.setRgbIdle(parseInt(rgbIdleOptions[idx].value, 10))
    } else if (sec === "gpuPower" && idx >= 0 && idx < gpuPowerOptions.length) {
      root.svc.setGpuPower(gpuPowerOptions[idx].value)
    } else if (sec === "gpuMode" && idx >= 0 && idx < gpuModeOptions.length) {
      root.svc.setGpuMode(gpuModeOptions[idx].value)
    }
  }

  function syncSettings() {
    if (!root.svc) return
    root.svc.settings = root.settings || ({})
    root.svc.panelOpen = root.opened
  }

  onSvcChanged: syncSettings()
  onSettingsChanged: {
    localShowMetrics = setting("showMetrics", false) === true || String(setting("showMetrics", false)) === "true"
    syncSettings()
  }
  onOpenedChanged: {
    if (root.svc) root.svc.panelOpen = root.opened
    if (root.opened) {
      root.cursorActive = false
      root.focusSection = "mode"
      root.selectedIndex = defaultIndexForSection("mode")
    }
  }
  Component.onCompleted: Qt.callLater(syncSettings)

  Connections {
    target: root.svc
    function onOmenKeyPressed() {
      root.toggle()
    }
  }

  function modeIcon() {
    if (!root.svc || !root.svc.connected) return "󰈐"
    if (root.svc.guardEngaged || root.svc.fanMode === "max") return "󰈐"
    if (root.svc.mode === "performance") return "󰓅"
    if (root.svc.mode === "eco") return "󰌪"
    if (root.svc.mode === "cool") return "󰜗"
    return "󰾅"
  }

  function modeTitle() {
    if (!root.svc) return "OFFLINE"
    if (!root.svc.connected) return "HELPER DISCONNECTED"
    if (root.svc.guardEngaged) return "THERMAL GUARD · MAX FAN"
    var m = root.svc.mode ? root.svc.mode.toUpperCase() : "BALANCED"
    var f = root.svc.fanMode ? root.svc.fanMode.toUpperCase() : "AUTO"
    return m + " · FAN " + f + (root.svc.board ? " · " + root.svc.board : "")
  }

  function formatRpmShort(rpm) {
    if (rpm < 0) return "—"
    if (rpm === 0) return "0"
    if (rpm >= 1000) return (rpm / 1000.0).toFixed(1) + "k"
    return String(rpm)
  }

  function barLabelText() {
    if (!root.localShowMetrics || button.vertical || !root.svc || !root.svc.connected) return ""
    var parts = []
    if (root.svc.cpuTemp >= 0) parts.push(root.svc.cpuTemp + "°")
    var avgFan = -1
    if (root.svc.fan1Rpm >= 0 && root.svc.fan2Rpm >= 0) {
      avgFan = Math.round((root.svc.fan1Rpm + root.svc.fan2Rpm) / 2)
    } else if (root.svc.fan1Rpm >= 0) {
      avgFan = root.svc.fan1Rpm
    }
    if (avgFan >= 0) parts.push(formatRpmShort(avgFan))
    return parts.join(" ")
  }

  function barTooltipText() {
    if (!root.svc) return "Ohman service unavailable"
    if (!root.svc.connected) return "Ohman disconnected\n" + (root.svc.lastError || "Check ohman-helper.service")
    var lines = [root.svc.model + " (" + root.svc.mode + ")"]
    if (root.svc.cpuTemp >= 0) {
      var tempLine = "CPU: " + root.svc.cpuTemp + "°C"
      if (root.svc.ambientTemp >= 0) tempLine += " · Chassis: " + root.svc.ambientTemp + "°C"
      lines.push(tempLine)
    }
    if (root.svc.fan1Rpm >= 0) {
      lines.push("Fans: " + root.svc.fan1Rpm + " / " + (root.svc.fan2Rpm >= 0 ? root.svc.fan2Rpm : 0) + " RPM (" + root.svc.fanMode + ")")
    }
    if (root.svc.gpuPresent) {
      if (root.svc.gpuState === "asleep") lines.push("GPU: asleep (0 W)")
      else if (root.svc.gpuTemp >= 0) lines.push("GPU: " + root.svc.gpuTemp + "°C · " + root.svc.gpuWatts + " W")
    }
    lines.push("Left click: open · Middle click: RGB · Right click: toggle readout")
    return lines.join("\n")
  }

  function zoneColor(zoneIndex) {
    if (!root.svc || !root.svc.rgbZones || root.svc.rgbZones.length <= zoneIndex) return "#FFFFFF"
    return root.svc.rgbZones[zoneIndex]
  }

  visible: root.svc !== null
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  FontMetrics {
    id: labelMetrics
    font.family: root.bar ? root.bar.fontFamily : Style.font.family
    font.pixelSize: Style.bar.iconFont
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.modeIcon()
    labelText: root.barLabelText()
    active: root.svc ? (root.svc.guardEngaged || root.svc.fanMode === "max" || root.svc.mode === "performance") : false
    activeColor: root.svc && root.svc.guardEngaged ? "#ef4444" : Commons.Color.accent
    dimmed: !root.svc || !root.svc.connected
    slotSize: {
      if (vertical || labelText === "") return Style.bar.iconSlot
      return Math.max(Style.bar.iconSlot * 2, Math.ceil(labelMetrics.advanceWidth(labelText)) + Style.bar.iconCanvas + Style.space(14))
    }
    tooltipText: root.barTooltipText()

    onPressed: function(b) {
      if (b === Qt.RightButton) {
        root.localShowMetrics = !root.localShowMetrics
      } else if (b === Qt.MiddleButton) {
        if (root.svc && root.svc.rgbAvailable) root.svc.setRgbPower(!root.svc.rgbOn)
      } else {
        root.toggle()
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(410))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      onMoveRequested: function(dx, dy) { root.moveCursor(dx, dy) }
      onActivateRequested: root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(12)

        // ---------- Hero: icon · laptop name & state · live CPU temp ----------
        Item {
          width: parent.width
          implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight, heroTemp.implicitHeight)

          Text {
            id: heroIcon
            textFormat: Text.PlainText
            text: root.modeIcon()
            color: root.svc && root.svc.guardEngaged ? "#ef4444" : root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.display
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Behavior on color { ColorAnimation { duration: Style.duration(180) } }
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.space(12)
            anchors.right: heroTemp.left
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              textFormat: Text.PlainText
              text: root.svc ? root.svc.model : "Ohman"
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              textFormat: Text.PlainText
              text: root.modeTitle()
              color: root.svc && root.svc.guardEngaged ? "#ef4444" : Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.0
              elide: Text.ElideRight
              width: parent.width
            }
          }

          Text {
            id: heroTemp
            textFormat: Text.PlainText
            text: root.svc && root.svc.cpuTemp >= 0 ? (root.svc.cpuTemp + "°C") : "—"
            color: root.svc && root.svc.cpuTemp >= 90 ? "#ef4444" : root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.display
            font.bold: true
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        // ---------- Error banner (if disconnected) ----------
        BorderSurface {
          visible: !root.svc || !root.svc.connected
          width: parent.width
          implicitHeight: errText.implicitHeight + Style.space(14)
          radius: Style.cornerRadius
          color: Qt.rgba(0.94, 0.27, 0.27, 0.14)
          borderSpec: Border.flat("#ef4444", 1)

          Text {
            id: errText
            textFormat: Text.PlainText
            anchors.fill: parent
            anchors.margins: Style.space(7)
            wrapMode: Text.Wrap
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            text: root.svc && root.svc.lastError
              ? root.svc.lastError
              : "Cannot reach /run/ohman/helper.sock. Ensure ohman-helper.service is running and your session has group 'ohman'."
          }
        }

        // ---------- Telemetry summary tiles ----------
        Row {
          visible: root.svc && root.svc.connected
          width: parent.width
          spacing: Style.space(8)

          BorderSurface {
            width: (parent.width - Style.space(16)) / 3
            implicitHeight: fanCol.implicitHeight + Style.space(12)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.bar.foreground, Commons.Color.accent)
            borderSpec: Border.controlSpec("normal", root.bar.foreground, Commons.Color.accent)

            Column {
              id: fanCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(8)
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                text: "FANS"
                color: Qt.darker(root.bar.foreground, 1.4)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: root.svc && root.svc.fan1Rpm >= 0
                  ? (root.svc.fan1Rpm + " / " + (root.svc.fan2Rpm >= 0 ? root.svc.fan2Rpm : 0))
                  : "—"
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
                elide: Text.ElideRight
                width: parent.width
              }
              Text {
                textFormat: Text.PlainText
                text: "RPM"
                color: Qt.darker(root.bar.foreground, 1.5)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          BorderSurface {
            width: (parent.width - Style.space(16)) / 3
            implicitHeight: fanCol.implicitHeight + Style.space(12)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.bar.foreground, Commons.Color.accent)
            borderSpec: Border.controlSpec("normal", root.bar.foreground, Commons.Color.accent)

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(8)
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                text: "CHASSIS"
                color: Qt.darker(root.bar.foreground, 1.4)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: root.svc && root.svc.ambientTemp >= 0 ? (root.svc.ambientTemp + "°C") : "—"
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: root.svc && root.svc.onBattery ? "On Battery" : "AC Power"
                color: Qt.darker(root.bar.foreground, 1.5)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          BorderSurface {
            width: (parent.width - Style.space(16)) / 3
            implicitHeight: fanCol.implicitHeight + Style.space(12)
            radius: Style.cornerRadius
            color: Style.normalFillFor(root.bar.foreground, Commons.Color.accent)
            borderSpec: Border.controlSpec("normal", root.bar.foreground, Commons.Color.accent)

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(8)
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                text: "GPU"
                color: Qt.darker(root.bar.foreground, 1.4)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: {
                  if (!root.svc || !root.svc.gpuPresent) return "iGPU"
                  if (root.svc.gpuState === "asleep") return "Asleep"
                  return root.svc.gpuTemp >= 0 ? (root.svc.gpuTemp + "°C") : "Active"
                }
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: {
                  if (!root.svc || !root.svc.gpuPresent) return "Integrated"
                  if (root.svc.gpuState === "asleep") return "0 W"
                  if (root.svc.gpuWatts >= 0) return root.svc.gpuWatts.toFixed(0) + " W"
                  return "RTX"
                }
                color: Qt.darker(root.bar.foreground, 1.5)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
          }
        }

        // ---------- Performance Mode ----------
        PanelSeparator {
          visible: root.svc && root.svc.connected
          width: parent.width
          foreground: root.bar.foreground
        }

        Column {
          visible: root.svc && root.svc.connected
          width: parent.width
          spacing: Style.space(8)

          Item {
            width: parent.width
            implicitHeight: modeHeader.implicitHeight

            PanelSectionHeader {
              id: modeHeader
              text: "PERFORMANCE MODE"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              anchors.left: parent.left
            }

            Text {
              textFormat: Text.PlainText
              visible: root.svc && root.svc.platformProfile !== ""
              text: "PPD: " + (root.svc ? root.svc.platformProfile : "")
              color: Qt.darker(root.bar.foreground, 1.5)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              anchors.right: parent.right
              anchors.verticalCenter: modeHeader.verticalCenter
            }
          }

          ButtonGroup {
            width: parent.width
            focusable: false
            foreground: root.bar.foreground
            background: root.bar.background
            accent: Commons.Color.accent
            fontFamily: root.bar.fontFamily
            cursorIndex: root.cursorActive && root.focusSection === "mode" ? root.selectedIndex : -1
            value: root.svc ? root.svc.mode : "balanced"
            options: root.modeOptions
            onChanged: function(v) {
              if (root.svc) root.svc.setMode(v)
            }
            onHovered: function(idx, h) {
              if (h) { root.focusSection = "mode"; root.selectedIndex = idx; root.cursorActive = true }
            }
          }
        }

        // ---------- Fan Control ----------
        PanelSeparator {
          visible: root.svc && root.svc.connected
          width: parent.width
          foreground: root.bar.foreground
        }

        Column {
          visible: root.svc && root.svc.connected
          width: parent.width
          spacing: Style.space(8)

          Item {
            width: parent.width
            implicitHeight: fanHeader.implicitHeight

            PanelSectionHeader {
              id: fanHeader
              text: "FAN CONTROL"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              anchors.left: parent.left
            }

            Text {
              textFormat: Text.PlainText
              visible: root.svc && root.svc.fanMode === "manual"
              text: root.svc && root.svc.thermalGuard ? "Guard ≥95°C" : "Guard off"
              color: Qt.darker(root.bar.foreground, 1.5)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              anchors.right: parent.right
              anchors.verticalCenter: fanHeader.verticalCenter
            }
          }

          ButtonGroup {
            width: parent.width
            focusable: false
            foreground: root.bar.foreground
            background: root.bar.background
            accent: Commons.Color.accent
            fontFamily: root.bar.fontFamily
            cursorIndex: root.cursorActive && root.focusSection === "fan" ? root.selectedIndex : -1
            value: root.svc ? root.svc.fanMode : "auto"
            options: root.fanOptions
            onChanged: function(v) {
              if (!root.svc) return
              if (v === "manual") root.svc.setFanMode("manual", root.svc.manualPct)
              else root.svc.setFanMode(v)
            }
            onHovered: function(idx, h) {
              if (h) { root.focusSection = "fan"; root.selectedIndex = idx; root.cursorActive = true }
            }
          }

          // Manual fan speed slider
          BorderSurface {
            visible: root.svc && root.svc.fanMode === "manual"
            width: parent.width
            implicitHeight: manualCol.implicitHeight + Style.space(8)
            radius: Style.cornerRadius
            color: "transparent"
            borderSpec: root.cursorActive && root.focusSection === "fanSlider"
              ? Border.controlSpec("hover-cursor", root.bar.foreground, Commons.Color.accent)
              : Border.flat("transparent", 0)

            Column {
              id: manualCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(4)
              anchors.rightMargin: Style.space(4)
              spacing: Style.space(4)

              Item {
                width: parent.width
                implicitHeight: manualLabel.implicitHeight

                Text {
                  id: manualLabel
                  textFormat: Text.PlainText
                  text: "Manual Target"
                  color: Qt.darker(root.bar.foreground, 1.35)
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.caption
                  anchors.left: parent.left
                }

                Text {
                  textFormat: Text.PlainText
                  text: {
                    var pct = Math.round(fanSlider.liveValue)
                    if (pct === 0) return "0% (Off)"
                    var estRpm = Math.round((pct / 100.0) * (root.svc ? root.svc.fanMaxLevel : 57)) * 100
                    return pct + "% (~" + estRpm + " RPM)"
                  }
                  color: root.bar.foreground
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  anchors.right: parent.right
                }
              }

              PanelSlider {
                id: fanSlider
                width: parent.width
                bar: root.bar
                minimum: 0
                maximum: 100
                step: 5
                integer: true
                tickCount: 11
                value: root.svc ? root.svc.manualPct : 45
                onReleased: function(v) {
                  var snapped = Math.round(v / 5) * 5
                  if (snapped > 0 && snapped < 35) snapped = 35
                  if (root.svc) root.svc.setFanMode("manual", snapped)
                }
              }
            }
          }
        }

        // ---------- 4-Zone Keyboard RGB ----------
        PanelSeparator {
          visible: root.svc && root.svc.connected && root.svc.rgbAvailable
          width: parent.width
          foreground: root.bar.foreground
        }

        Column {
          visible: root.svc && root.svc.connected && root.svc.rgbAvailable
          width: parent.width
          spacing: Style.space(8)

          Item {
            width: parent.width
            implicitHeight: Math.max(rgbHeader.implicitHeight, rgbSwitch.implicitHeight)

            PanelSectionHeader {
              id: rgbHeader
              text: "KEYBOARD RGB (4-ZONE)"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
            }

            ToggleSwitch {
              id: rgbSwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              trackHeight: 20
              foreground: root.bar.foreground
              accent: Commons.Color.accent
              hasCursor: root.cursorActive && root.focusSection === "rgbToggle"
              checked: root.svc ? root.svc.rgbOn : false
              onToggled: {
                if (root.svc) root.svc.setRgbPower(!root.svc.rgbOn)
              }
              onHovered: function(h) {
                if (h) { root.focusSection = "rgbToggle"; root.selectedIndex = 0; root.cursorActive = true }
              }
            }
          }

          // Zone selector (physical order: Left=2, Mid=1, Right=0, WASD=3)
          ButtonGroup {
            width: parent.width
            focusable: false
            foreground: root.bar.foreground
            background: root.bar.background
            accent: Commons.Color.accent
            fontFamily: root.bar.fontFamily
            cursorIndex: root.cursorActive && root.focusSection === "rgbZone" ? root.selectedIndex : -1
            value: root.rgbTarget
            options: root.rgbZoneOptions
            onChanged: function(v) { root.rgbTarget = v }
            onHovered: function(idx, h) {
              if (h) { root.focusSection = "rgbZone"; root.selectedIndex = idx; root.cursorActive = true }
            }
          }

          // Current 4-zone live color strip preview
          Row {
            width: parent.width
            spacing: Style.space(4)

            Repeater {
              model: [
                { id: "2", idx: 2, label: "Left" },
                { id: "1", idx: 1, label: "Mid" },
                { id: "0", idx: 0, label: "Right" },
                { id: "3", idx: 3, label: "WASD" }
              ]

              Rectangle {
                required property var modelData
                width: (parent.width - Style.space(12)) / 4
                height: Style.space(6)
                radius: height / 2
                opacity: root.svc && root.svc.rgbOn ? 1.0 : 0.25
                color: root.zoneColor(modelData.idx)
                border.width: root.rgbTarget === modelData.id ? 1 : 0
                border.color: root.bar.foreground

                Behavior on color { ColorAnimation { duration: Style.duration(160) } }
                Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.rgbTarget = modelData.id
                }
              }
            }
          }

          // Color preset swatches
          Row {
            width: parent.width
            spacing: Style.space(8)

            Repeater {
              model: root.colorPresets

              Rectangle {
                required property var modelData
                required property int index
                readonly property bool hasKeyCursor: root.cursorActive && root.focusSection === "rgbPresets" && root.selectedIndex === index
                width: Math.floor((parent.width - Style.space(8) * (root.colorPresets.length - 1)) / root.colorPresets.length)
                height: width
                radius: Style.cornerRadius > 0 ? width / 2 : 2
                color: modelData.hex
                border.width: (swatchMouse.containsMouse || hasKeyCursor) ? 2 : 1
                border.color: (swatchMouse.containsMouse || hasKeyCursor) ? root.bar.foreground : Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.3)
                scale: swatchMouse.pressed ? 0.9 : ((swatchMouse.containsMouse || hasKeyCursor) ? 1.1 : 1.0)

                Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

                MouseArea {
                  id: swatchMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: {
                    if (containsMouse) { root.focusSection = "rgbPresets"; root.selectedIndex = index; root.cursorActive = true }
                  }
                  onClicked: {
                    if (root.svc) root.svc.setRgbColor(root.rgbTarget, modelData.hex)
                  }
                }
              }
            }
          }

          // Keyboard brightness slider (scales RGB channels like Ohman Engine.cs)
          BorderSurface {
            visible: root.svc && root.svc.rgbOn
            width: parent.width
            implicitHeight: rgbBrightRow.implicitHeight + Style.space(6)
            radius: Style.cornerRadius
            color: "transparent"
            borderSpec: root.cursorActive && root.focusSection === "rgbSlider"
              ? Border.controlSpec("hover-cursor", root.bar.foreground, Commons.Color.accent)
              : Border.flat("transparent", 0)

            Row {
              id: rgbBrightRow
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(4)
              anchors.rightMargin: Style.space(4)
              spacing: Style.space(10)

              Text {
                textFormat: Text.PlainText
                text: "󰃠"
                color: Qt.darker(root.bar.foreground, 1.3)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.body
                anchors.verticalCenter: parent.verticalCenter
              }

              PanelSlider {
                id: rgbSlider
                width: parent.width - Style.space(58)
                bar: root.bar
                minimum: 10
                maximum: 100
                step: 10
                integer: true
                value: root.svc ? root.svc.rgbLevel : 100
                onReleased: function(v) {
                  if (root.svc) root.svc.setRgbPower(true, Math.round(v))
                }
              }

              Text {
                textFormat: Text.PlainText
                text: Math.round(rgbSlider.liveValue) + "%"
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                width: Style.space(32)
                horizontalAlignment: Text.AlignRight
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          // Auto-off inactivity timeout selector
          Item {
            width: parent.width
            implicitHeight: Math.max(rgbIdleLabel.implicitHeight, rgbIdleGroup.implicitHeight)

            Text {
              id: rgbIdleLabel
              textFormat: Text.PlainText
              text: "Auto-off"
              color: Qt.darker(root.bar.foreground, 1.35)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
            }

            ButtonGroup {
              id: rgbIdleGroup
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              focusable: false
              foreground: root.bar.foreground
              background: root.bar.background
              accent: Commons.Color.accent
              fontFamily: root.bar.fontFamily
              cursorIndex: root.cursorActive && root.focusSection === "rgbIdle" ? root.selectedIndex : -1
              value: root.svc && root.svc.rgbAutoOff ? String(root.svc.rgbIdleTimeout) : "0"
              options: root.rgbIdleOptions
              onChanged: function(v) {
                if (root.svc) root.svc.setRgbIdle(parseInt(v, 10))
              }
              onHovered: function(idx, h) {
                if (h) { root.focusSection = "rgbIdle"; root.selectedIndex = idx; root.cursorActive = true }
              }
            }
          }
        }

        // ---------- GPU Power & Graphics Mode ----------
        PanelSeparator {
          visible: root.svc && root.svc.connected
          width: parent.width
          foreground: root.bar.foreground
        }

        Column {
          visible: root.svc && root.svc.connected
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            text: "GPU POWER & GRAPHICS"
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          ButtonGroup {
            width: parent.width
            focusable: false
            foreground: root.bar.foreground
            background: root.bar.background
            accent: Commons.Color.accent
            fontFamily: root.bar.fontFamily
            cursorIndex: root.cursorActive && root.focusSection === "gpuPower" ? root.selectedIndex : -1
            value: root.svc ? root.svc.gpuPowerPreset : "base"
            options: root.gpuPowerOptions
            onChanged: function(v) {
              if (root.svc) root.svc.setGpuPower(v)
            }
            onHovered: function(idx, h) {
              if (h) { root.focusSection = "gpuPower"; root.selectedIndex = idx; root.cursorActive = true }
            }
          }

          Item {
            visible: root.svc && ((root.svc.gpuModesMask & 3) === 3)
            width: parent.width
            implicitHeight: Math.max(gfxLabel.implicitHeight, gfxGroup.implicitHeight)

            Text {
              id: gfxLabel
              textFormat: Text.PlainText
              text: "Graphics"
              color: Qt.darker(root.bar.foreground, 1.35)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
            }

            ButtonGroup {
              id: gfxGroup
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              focusable: false
              foreground: root.bar.foreground
              background: root.bar.background
              accent: Commons.Color.accent
              fontFamily: root.bar.fontFamily
              cursorIndex: root.cursorActive && root.focusSection === "gpuMode" ? root.selectedIndex : -1
              value: {
                if (root.svc && root.svc.pendingGpuMode) return root.svc.pendingGpuMode
                return (root.svc && root.svc.gpuMode === 3) ? "igpu" : "hybrid"
              }
              options: root.gpuModeOptions
              onChanged: function(v) {
                if (root.svc) root.svc.setGpuMode(v)
              }
              onHovered: function(idx, h) {
                if (h) { root.focusSection = "gpuMode"; root.selectedIndex = idx; root.cursorActive = true }
              }
            }
          }

          Text {
            visible: root.svc && root.svc.pendingGpuMode !== ""
            textFormat: Text.PlainText
            text: "Graphics switch (" + (root.svc ? root.svc.pendingGpuMode : "") + ") takes effect after reboot."
            color: Commons.Color.accent
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.Wrap
            width: parent.width
          }
        }
      }
    }
  }
}
// qmllint enable missing-property
