import QtQuick
import Quickshell.Io
import Quickshell.Wayland

Item {
  id: root

  property var shell: null
  property var manifest: null
  property var settings: ({})

  // Connection & hardware state
  property bool connected: false
  property string lastError: ""
  property bool busy: false
  property bool panelOpen: false

  property string model: "HP OMEN"
  property string board: ""
  property int cpuTemp: -1
  property int ambientTemp: -1
  property int fan1Rpm: -1
  property int fan2Rpm: -1
  property int fanMaxLevel: 57
  property bool maxFan: false
  property bool onBattery: false
  property string platformProfile: ""

  // GPU telemetry & controls
  property bool gpuPresent: false
  property string gpuState: "none"
  property string gpuName: ""
  property int gpuTemp: -1
  property real gpuWatts: -1
  property real gpuLimitWatts: -1

  property string gpuPowerPreset: "base"
  property int gpuPeakTemp: 87
  property int gpuMode: 0
  property int gpuModesMask: 3
  property string pendingGpuMode: ""

  // 4-zone RGB lighting (HP order: 0=Right, 1=Mid, 2=Left, 3=WASD)
  property bool rgbAvailable: false
  property bool rgbOn: false
  property int rgbLevel: 100
  property var rgbZones: ["#FFFFFF", "#FFFFFF", "#FFFFFF", "#FFFFFF"]
  property bool rgbAutoBlanked: false
  property bool rgbAutoOff: true
  property int rgbIdleTimeout: 5

  // Mode & fan policy
  property string mode: "balanced"
  property string fanMode: "auto"
  property int manualPct: 45
  property bool guardEngaged: false

  // Action queue & idle restore state
  property var actionQueue: []
  property bool fullLoaded: false
  property bool restoreAfterUnlock: false
  property bool startupChecked: false

  signal omenKeyPressed()

  readonly property string helperPath: decodeURIComponent(String(Qt.resolvedUrl("bin/ohmanctl")).replace(/^file:\/\//, ""))
  readonly property bool showMetrics: setting("showMetrics", false) === true || String(setting("showMetrics", false)) === "true"
  readonly property bool syncPowerProfile: setting("syncPowerProfile", true) !== false && String(setting("syncPowerProfile", true)) !== "false"
  readonly property bool thermalGuard: setting("thermalGuard", true) !== false && String(setting("thermalGuard", true)) !== "false"
  readonly property int pollInterval: boundedInteger("pollInterval", 4000, 2000, 30000)

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function boundedInteger(name, fallback, minimum, maximum) {
    var value = parseInt(String(setting(name, fallback)), 10)
    if (!isFinite(value)) value = fallback
    return Math.max(minimum, Math.min(maximum, value))
  }

  function applyPayload(raw) {
    var text = String(raw || "").trim()
    if (text === "") return
    var data
    try {
      data = JSON.parse(text)
    } catch (e) {
      root.lastError = "Invalid helper JSON"
      return
    }

    root.connected = data.connected === true
    root.lastError = data.error ? String(data.error) : ""
    if (!root.connected) return

    if (data.model) root.model = String(data.model)
    if (data.board) root.board = String(data.board)
    root.cpuTemp = typeof data.cpuTemp === "number" ? Math.round(data.cpuTemp) : -1
    root.ambientTemp = typeof data.ambientTemp === "number" ? Math.round(data.ambientTemp) : -1
    root.fan1Rpm = typeof data.fan1Rpm === "number" ? Math.round(data.fan1Rpm) : -1
    root.fan2Rpm = typeof data.fan2Rpm === "number" ? Math.round(data.fan2Rpm) : -1
    root.fanMaxLevel = typeof data.fanMaxLevel === "number" ? data.fanMaxLevel : 57
    root.maxFan = data.maxFan === true
    root.onBattery = data.onBattery === true
    if (data.platformProfile !== undefined) root.platformProfile = String(data.platformProfile || "")
    if (typeof data.gpuModesMask === "number") root.gpuModesMask = data.gpuModesMask

    if (data.gpu && typeof data.gpu === "object") {
      root.gpuPresent = data.gpu.present === true
      root.gpuState = String(data.gpu.state || "none")
      if (data.gpu.name) root.gpuName = String(data.gpu.name)
      root.gpuTemp = typeof data.gpu.temp === "number" ? Math.round(data.gpu.temp) : -1
      root.gpuWatts = typeof data.gpu.watts === "number" ? data.gpu.watts : -1
      root.gpuLimitWatts = typeof data.gpu.limitWatts === "number" ? data.gpu.limitWatts : -1
    }

    if (data.gpuPower && typeof data.gpuPower === "object" && data.gpuPower.preset) {
      if (root.fullLoaded || (data.lighting && data.lighting.available)) {
        root.gpuPowerPreset = String(data.gpuPower.preset)
        root.gpuPeakTemp = typeof data.gpuPower.peakTemp === "number" ? data.gpuPower.peakTemp : 87
      }
    }

    if (data.lighting && typeof data.lighting === "object" && data.lighting.available) {
      root.fullLoaded = true
      root.rgbAvailable = true
      root.rgbOn = data.lighting.on === true
      root.rgbLevel = typeof data.lighting.level === "number" ? data.lighting.level : 100
      if (Array.isArray(data.lighting.zones) && data.lighting.zones.length === 4) {
        root.rgbZones = data.lighting.zones.map(function(z) { return String(z) })
      }
      if (typeof data.gpuMode === "number") root.gpuMode = data.gpuMode
      if (data.gpuPower && data.gpuPower.preset) root.gpuPowerPreset = String(data.gpuPower.preset)
    }

    if (data.saved && typeof data.saved === "object") {
      if (data.saved.mode) root.mode = String(data.saved.mode)
      if (data.saved.fanMode) root.fanMode = String(data.saved.fanMode)
      if (typeof data.saved.manualPct === "number") root.manualPct = Math.round(data.saved.manualPct)
      root.guardEngaged = data.saved.guardEngaged === true
      root.pendingGpuMode = data.saved.pendingGpuMode ? String(data.saved.pendingGpuMode) : ""
      root.rgbAutoBlanked = data.saved.rgbAutoBlanked === true
      if (data.saved.rgbAutoOff !== undefined) root.rgbAutoOff = data.saved.rgbAutoOff === true
      if (typeof data.saved.rgbIdleTimeout === "number" && data.saved.rgbIdleTimeout >= 5) {
        root.rgbIdleTimeout = Math.max(5, Math.min(3600, Math.round(data.saved.rgbIdleTimeout)))
      }
      if (!root.startupChecked && root.rgbAutoBlanked) {
        root.startupChecked = true
        root.restoreAfterUnlock = true
        root.checkLockState()
      }
    }
  }

  function enqueue(args, isStatus) {
    var queue = root.actionQueue.slice()
    if (isStatus) {
      if (worker.running && worker.isStatus) return
      for (var i = 0; i < queue.length; i++) {
        if (queue[i].isStatus) return
      }
    }
    queue.push({ args: args, isStatus: !!isStatus })
    root.actionQueue = queue
    startNext()
  }

  function startNext() {
    if (worker.running || root.actionQueue.length === 0) {
      root.busy = worker.running && !worker.isStatus
      return
    }
    var queue = root.actionQueue.slice()
    var item = queue.shift()
    root.actionQueue = queue
    worker.isStatus = item.isStatus
    worker.command = [root.helperPath].concat(item.args)
    root.busy = !item.isStatus
    worker.running = true
  }

  function refresh(full) {
    enqueue(full ? ["status", "--full"] : ["status"], true)
  }

  function setMode(nextMode) {
    root.mode = nextMode
    var args = ["set-mode", nextMode]
    if (!root.syncPowerProfile) args.push("--no-sync")
    enqueue(args, false)
  }

  function setFanMode(nextFanMode, pct) {
    root.fanMode = nextFanMode
    if (nextFanMode === "manual" && pct !== undefined) root.manualPct = pct
    var args = ["set-fan", nextFanMode]
    if (nextFanMode === "manual" && pct !== undefined) args.push(String(Math.round(pct)))
    enqueue(args, false)
  }

  function setGpuPower(preset) {
    root.gpuPowerPreset = preset
    enqueue(["set-gpu-power", preset], false)
  }

  function setGpuMode(modeName) {
    root.pendingGpuMode = modeName
    enqueue(["set-gpu-mode", modeName], false)
  }

  function setRgbPower(on, level) {
    root.rgbOn = !!on
    root.rgbAutoBlanked = false
    if (level !== undefined) root.rgbLevel = Math.round(level)
    var args = ["set-rgb-power", on ? "on" : "off"]
    if (level !== undefined) args.push(String(Math.round(level)))
    enqueue(args, false)
  }

  function setRgbColor(zoneSpec, hexColor) {
    var nextZones = root.rgbZones.slice()
    if (zoneSpec === "all") {
      nextZones = [hexColor, hexColor, hexColor, hexColor]
    } else {
      var idx = parseInt(zoneSpec, 10)
      if (idx >= 0 && idx < 4) nextZones[idx] = hexColor
    }
    root.rgbZones = nextZones
    root.rgbOn = true
    root.rgbAutoBlanked = false
    enqueue(["set-rgb-color", String(zoneSpec), String(hexColor)], false)
  }

  function setRgbIdle(seconds) {
    var secs = Math.max(0, Math.min(3600, Math.round(seconds)))
    if (secs === 0) {
      root.rgbAutoOff = false
      root.restoreAfterUnlock = false
      unlockPoll.stop()
    } else {
      root.rgbAutoOff = true
      root.rgbIdleTimeout = secs
    }
    enqueue(["set-rgb-idle", String(secs)], false)
  }

  function checkLockState() {
    if (!root.restoreAfterUnlock || lockStateReader.running) return
    lockStateReader.outputText = ""
    lockStateReader.running = true
  }

  function handleRgbActivity(isIdle) {
    if (!root.rgbAutoOff || !root.connected || !root.rgbAvailable) return
    if (isIdle) {
      root.restoreAfterUnlock = false
      unlockPoll.stop()
      if (root.rgbOn) {
        root.enqueue(["rgb-idle-off"], false)
      }
    } else {
      if (root.rgbAutoBlanked) {
        root.restoreAfterUnlock = true
        root.checkLockState()
      }
    }
  }

  IdleMonitor {
    id: idleMonitor
    enabled: root.rgbAutoOff && root.connected && root.rgbAvailable
    timeout: root.rgbIdleTimeout
    respectInhibitors: false
    onIsIdleChanged: root.handleRgbActivity(isIdle)
  }

  Timer {
    id: unlockPoll
    interval: 250
    repeat: false
    onTriggered: root.checkLockState()
  }

  Process {
    id: lockStateReader
    property string outputText: ""
    command: ["omarchy-shell", "lock", "isLocked"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: lockStateReader.outputText = text
    }
    onExited: function(exitCode) {
      if (!root.restoreAfterUnlock) return
      if (exitCode === 0 && String(outputText || "").trim() === "true") {
        unlockPoll.restart()
      } else {
        root.restoreAfterUnlock = false
        root.enqueue(["rgb-idle-restore"], false)
      }
    }
  }

  Process {
    id: worker
    property bool isStatus: true
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyPayload(text)
    }
    onExited: {
      root.busy = false
      Qt.callLater(root.startNext)
    }
  }

  // Listen for physical OMEN key presses via ohman-helper OpSubscribe
  Process {
    id: keyWatcher
    command: [root.helperPath, "watch-keys"]
    running: true
    stdout: SplitParser {
      onRead: function(line) {
        if (String(line || "").trim() === "omen-key") {
          root.omenKeyPressed()
        }
      }
    }
    onExited: {
      keyWatcherRestart.restart()
    }
  }

  Timer {
    id: keyWatcherRestart
    interval: 10000
    repeat: false
    onTriggered: keyWatcher.running = true
  }

  // Background telemetry poll
  Timer {
    id: pollTimer
    interval: root.panelOpen ? Math.min(root.pollInterval, 2500) : root.pollInterval
    running: true
    repeat: true
    onTriggered: root.refresh(root.panelOpen || !root.fullLoaded)
  }

  // Keep-alive + thermal guard while in Manual or Max fan mode
  Timer {
    id: keepaliveTimer
    interval: 35000
    running: root.connected && (root.fanMode === "manual" || root.fanMode === "max")
    repeat: true
    onTriggered: {
      var args = ["keepalive"]
      if (!root.thermalGuard) args.push("--no-guard")
      root.enqueue(args, true)
    }
  }

  onPanelOpenChanged: {
    if (panelOpen) root.refresh(true)
  }

  Component.onCompleted: {
    root.refresh(true)
  }
}
