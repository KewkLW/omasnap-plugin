import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "kewk.omasnap"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  property string hostUrl: normalizeHost(Quickshell.env("OMASNAP_HOST") || "http://snapmaker.local:8081")
  property bool popupOpen: false
  property bool online: false
  property bool serialConnected: false
  property int nozzleTemp: 0
  property int nozzleTarget: 0
  property int bedTemp: 0
  property int bedTarget: 0
  property real posX: 0
  property real posY: 0
  property real posZ: 0
  property real zOffset: 0
  property string printState: "IDLE"
  property real printPercent: 0
  property int activeTab: 0
  property real jogStep: 1.0
  property string lastAction: "Ready"

  function normalizeHost(raw) {
    var s = String(raw || "").trim().replace(/\/+$/, "")
    if (!s) return "http://snapmaker.local:8081"
    if (s.indexOf("http://") !== 0 && s.indexOf("https://") !== 0) s = "http://" + s
    return s.slice(0, 128)
  }

  FileView {
    id: hostFile
    path: root.configHome + "/omasnap/host"
    watchChanges: true
    printErrors: false
    onLoaded: {
      if (!Quickshell.env("OMASNAP_HOST")) {
        var line = String(text() || "").split(/\r?\n/)[0].trim()
        if (line) root.hostUrl = root.normalizeHost(line)
      }
    }
    onFileChanged: reload()
  }

  function close() { popupOpen = false }

  function sanitize(s) {
    return String(s === undefined || s === null ? "" : s).replace(/[<>]/g, "").slice(0, 120)
  }

  function pollStatus() {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", root.hostUrl + "/status")
    xhr.timeout = 2000
    xhr.onreadystatechange = function() {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      if (xhr.status === 200 && xhr.responseText.length < 4096) {
        try {
          var d = JSON.parse(xhr.responseText)
          root.online = true
          root.serialConnected = !!d.connected
          root.nozzleTemp = Number(d.nozzle) || 0
          root.nozzleTarget = Number(d.nozzleTarget) || 0
          root.bedTemp = Number(d.bed) || 0
          root.bedTarget = Number(d.bedTarget) || 0
          root.posX = Number(d.x) || 0
          root.posY = Number(d.y) || 0
          root.posZ = Number(d.z) || 0
          root.zOffset = Number(d.zOffset) || 0
          root.printState = sanitize(d.printState || "IDLE")
          root.printPercent = Number(d.printPercent) || 0
        } catch (e) {
          root.online = false
        }
      } else {
        root.online = false
        root.serialConnected = false
      }
    }
    xhr.send()
  }

  function sendGcode(gcode, label) {
    var xhr = new XMLHttpRequest()
    xhr.open("POST", root.hostUrl + "/gcode")
    xhr.timeout = 3000
    xhr.onreadystatechange = function() {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      if (xhr.status === 200) {
        root.lastAction = sanitize("Sent: " + label)
        root.pollStatus()
      } else {
        root.lastAction = sanitize("Failed: " + label)
      }
    }
    xhr.send(gcode)
  }

  function jog(axis, delta) {
    var feed = axis === "Z" ? 900 : 3000
    var cmd = "G91\nG0 " + axis + delta.toFixed(2) + " F" + feed + "\nG90"
    sendGcode(cmd, axis + (delta >= 0 ? "+" : "") + delta.toFixed(1) + "mm")
  }

  function filamentOp(op) {
    if (root.printState !== "IDLE") {
      root.lastAction = "Busy printing — stop first"
      return
    }
    var needHeat = root.nozzleTemp < 200
    var lines = []
    if (needHeat) {
      lines.push("M104 S240")
      lines.push("M109 S240")
    }
    lines.push("G91")
    lines.push("M83")
    if (op === "load") {
      lines.push("G1 E45 F180")
      lines.push("G1 E-2 F1800")
    } else if (op === "unload") {
      lines.push("G1 E5 F180")
      lines.push("G1 E-55 F360")
    } else {
      lines.push("G1 E15 F180")
      lines.push("G1 E-1.5 F1800")
    }
    lines.push("G90")
    var lbl = (needHeat ? "Heat 240° -> " : "") + op.toUpperCase()
    sendGcode(lines.join("\n"), lbl)
  }

  function nudgeZOffset(delta) {
    var nextVal = Math.max(-2.0, Math.min(2.0, Math.round((root.zOffset + delta) * 1000) / 1000))
    var xhr = new XMLHttpRequest()
    xhr.open("POST", root.hostUrl + "/zoffset?v=" + nextVal.toFixed(3))
    xhr.timeout = 3000
    xhr.onreadystatechange = function() {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      if (xhr.status === 200) {
        root.zOffset = nextVal
        root.lastAction = sanitize("Z-Offset: " + nextVal.toFixed(3) + "mm")
        root.pollStatus()
      } else {
        root.lastAction = "Failed: Z-Offset"
      }
    }
    xhr.send()
  }

  function colorHex(c, fallback) {
    if (!c) return fallback
    var s = String(c)
    if (s.length === 9 && s[0] === "#") return "#" + s.slice(3)
    if (s.length === 7 && s[0] === "#") return s
    return fallback
  }

  function syncTheme() {
    var payload = {
      name: "omarchy",
      background: colorHex(Commons.Color.background, "#05182e"),
      surface: colorHex(Commons.Color.popups.background, "#031222"),
      foreground: colorHex(Commons.Color.foreground, "#f6dcac"),
      accent: colorHex(Commons.Color.accent, "#faa968"),
      muted: colorHex(Commons.Color.muted, "#2a6b78"),
      selection: colorHex(Commons.Color.popups.border, "#134e5a"),
      red: colorHex(Commons.Color.urgent, "#f85525"),
      green: colorHex(Commons.Color.accent, "#028391")
    }
    var xhr = new XMLHttpRequest()
    xhr.open("POST", root.hostUrl + "/theme")
    xhr.setRequestHeader("Content-Type", "application/json")
    xhr.timeout = 3000
    xhr.onreadystatechange = function() {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      root.lastAction = xhr.status === 200 ? "Synced theme -> faceplate" : "Theme sync failed"
    }
    xhr.send(JSON.stringify(payload))
  }

  function currentGoalText() {
    if (root.printState === "IDLE") {
      if (root.bedTarget > 0 && root.bedTemp < root.bedTarget - 2)
        return "HEATING BED: " + root.bedTemp + "° / " + root.bedTarget + "°C"
      if (root.nozzleTarget > 0 && root.nozzleTemp < root.nozzleTarget - 3)
        return "HEATING NOZZLE: " + root.nozzleTemp + "° / " + root.nozzleTarget + "°C"
      return "IDLE · READY"
    }
    if (root.printState === "PAUSED") return "PAUSED · " + Math.round(root.printPercent) + "%"
    if (root.bedTarget > 0 && root.bedTemp < root.bedTarget - 2) {
      var bp = Math.min(100, Math.max(0, Math.round((root.bedTemp / root.bedTarget) * 100)))
      return "HEATING BED: " + root.bedTemp + "° / " + root.bedTarget + "°C (" + bp + "%)"
    }
    if (root.nozzleTarget > 0 && root.nozzleTemp < root.nozzleTarget - 3) {
      var np = Math.min(100, Math.max(0, Math.round((root.nozzleTemp / root.nozzleTarget) * 100)))
      return "HEATING NOZZLE: " + root.nozzleTemp + "° / " + root.nozzleTarget + "°C (" + np + "%)"
    }
    return "PRINTING: " + root.printPercent.toFixed(1) + "%"
  }

  function currentGoalProgress() {
    if (root.bedTarget > 0 && root.bedTemp < root.bedTarget - 2)
      return Math.min(1.0, Math.max(0.0, root.bedTemp / root.bedTarget))
    if (root.nozzleTarget > 0 && root.nozzleTemp < root.nozzleTarget - 3)
      return Math.min(1.0, Math.max(0.0, root.nozzleTemp / root.nozzleTarget))
    if (root.printState !== "IDLE")
      return Math.min(1.0, Math.max(0.0, root.printPercent / 100.0))
    return 0.0
  }

  Component.onCompleted: pollStatus()

  Timer {
    id: pollTimer
    interval: root.popupOpen ? 1500 : 5000
    running: true
    repeat: true
    onTriggered: root.pollStatus()
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.online
      ? (root.printState !== "IDLE"
          ? ("󰐫 " + root.nozzleTemp + "°/" + root.bedTemp + "° · " + Math.round(root.printPercent) + "%")
          : ("󰐫 " + root.nozzleTemp + "°/" + root.bedTemp + "°"))
      : "󰐫 OFF"
    active: root.nozzleTarget > 0 || root.bedTarget > 0
    tooltipText: root.online
      ? ("OmaSnap A350 · Nozzle " + root.nozzleTemp + "°C / Bed " + root.bedTemp + "°C")
      : strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.syncTheme()
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen) root.pollStatus()
      }
    }
  }

  component SnapBtn: Rectangle {
    property string label: ""
    property bool accentStyle: false
    property bool dangerStyle: false
    signal clicked()

    height: Style.space(30)
    radius: Style.space(6)
    color: mouse.pressed
      ? Commons.Color.menu.selectedBackground
      : (dangerStyle ? Qt.alpha(Commons.Color.urgent, 0.25) : (accentStyle ? Commons.Color.menu.selectedBackground : Qt.alpha(Commons.Color.popups.text, 0.05)))
    border.width: 1
    border.color: dangerStyle
      ? Commons.Color.urgent
      : (accentStyle ? Commons.Color.accent : Qt.alpha(Commons.Color.popups.border, 0.45))

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: parent.label
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: parent.clicked()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      // Top Omarchy Faceplate Header
      RowLayout {
        width: parent.width
        Text {
          textFormat: Text.PlainText
          text: "⊞  " + strings.t("title")
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          Layout.fillWidth: true
        }
        Text {
          textFormat: Text.PlainText
          text: root.online ? (root.serialConnected ? "SERIAL LIVE" : "NO SERIAL") : "OFFLINE"
          color: root.serialConnected ? Commons.Color.accent : Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }

      // Workspace pills row (PRINT · CTRL · MACRO)
      RowLayout {
        width: parent.width
        spacing: Style.space(6)
        SnapBtn {
          Layout.fillWidth: true
          label: "PRINT"
          accentStyle: root.activeTab === 0
          onClicked: root.activeTab = 0
        }
        SnapBtn {
          Layout.fillWidth: true
          label: "CTRL"
          accentStyle: root.activeTab === 1
          onClicked: root.activeTab = 1
        }
        SnapBtn {
          Layout.fillWidth: true
          label: "G-CODE"
          accentStyle: root.activeTab === 2
          onClicked: root.activeTab = 2
        }
      }

      // TAB 0: PRINT DASHBOARD
      Column {
        width: parent.width
        spacing: Style.space(8)
        visible: root.activeTab === 0

        RowLayout {
          width: parent.width
          spacing: Style.space(8)

          Rectangle {
            Layout.fillWidth: true
            height: Style.space(68)
            radius: Style.space(6)
            color: Qt.alpha(Commons.Color.popups.text, 0.04)
            border.width: 1
            border.color: Qt.alpha(Commons.Color.popups.border, 0.45)
            Column {
              anchors.fill: parent
              anchors.margins: Style.space(8)
              spacing: Style.space(2)
              Text {
                textFormat: Text.PlainText
                text: "NOZZLE"
                color: Commons.Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Text {
                textFormat: Text.PlainText
                text: root.nozzleTemp + "°C"
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: "target " + root.nozzleTarget + "°C"
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }

          Rectangle {
            Layout.fillWidth: true
            height: Style.space(68)
            radius: Style.space(6)
            color: Qt.alpha(Commons.Color.popups.text, 0.04)
            border.width: 1
            border.color: Qt.alpha(Commons.Color.popups.border, 0.45)
            Column {
              anchors.fill: parent
              anchors.margins: Style.space(8)
              spacing: Style.space(2)
              Text {
                textFormat: Text.PlainText
                text: "HEATBED"
                color: Commons.Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Text {
                textFormat: Text.PlainText
                text: root.bedTemp + "°C"
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: "target " + root.bedTarget + "°C"
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }
        }

        // Live Goal & Progress Bar (Heating Bed / Heating Nozzle / Printing %)
        Rectangle {
          width: parent.width
          height: Style.space(42)
          radius: Style.space(6)
          color: Qt.alpha(Commons.Color.popups.text, 0.04)
          border.width: 1
          border.color: root.printState !== "IDLE" ? Commons.Color.accent : Qt.alpha(Commons.Color.popups.border, 0.45)
          visible: root.printState !== "IDLE" || root.bedTarget > 0 || root.nozzleTarget > 0

          Column {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            spacing: Style.space(6)
            Text {
              textFormat: Text.PlainText
              text: root.currentGoalText()
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
            }
            Rectangle {
              width: parent.width
              height: Style.space(6)
              radius: Style.space(3)
              color: Qt.alpha(Commons.Color.popups.text, 0.12)
              Rectangle {
                width: Math.max(Style.space(4), parent.width * root.currentGoalProgress())
                height: parent.height
                radius: parent.radius
                color: Commons.Color.accent
              }
            }
          }
        }

        // Position readout
        Rectangle {
          width: parent.width
          height: Style.space(32)
          radius: Style.space(6)
          color: Qt.alpha(Commons.Color.popups.text, 0.04)
          border.width: 1
          border.color: Qt.alpha(Commons.Color.popups.border, 0.45)
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "X:" + root.posX.toFixed(1) + "   Y:" + root.posY.toFixed(1) + "   Z:" + root.posZ.toFixed(2)
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: true
          }
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn {
            Layout.fillWidth: true
            label: "PREHEAT PETG"
            accentStyle: true
            onClicked: root.sendGcode("M104 S240\nM140 S75", "Preheat 240/75")
          }
          SnapBtn {
            Layout.fillWidth: true
            label: "COOL / STOP"
            dangerStyle: true
            onClicked: root.sendGcode("M104 S0\nM140 S0\nM106 S0\nM84", "Cool & Off")
          }
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn {
            Layout.fillWidth: true
            label: "HOME (G28)"
            onClicked: root.sendGcode("G28", "G28 Home")
          }
          SnapBtn {
            Layout.fillWidth: true
            label: "SYNC THEME"
            onClicked: root.syncTheme()
          }
        }
      }

      // TAB 1: MOTION ARMS, BED, FILAMENT & Z-OFFSET
      Column {
        width: parent.width
        spacing: Style.space(6)
        visible: root.activeTab === 1

        RowLayout {
          width: parent.width
          spacing: Style.space(4)
          SnapBtn { Layout.fillWidth: true; label: "0.1mm"; accentStyle: root.jogStep === 0.1;  onClicked: root.jogStep = 0.1 }
          SnapBtn { Layout.fillWidth: true; label: "1mm";   accentStyle: root.jogStep === 1.0;  onClicked: root.jogStep = 1.0 }
          SnapBtn { Layout.fillWidth: true; label: "10mm";  accentStyle: root.jogStep === 10.0; onClicked: root.jogStep = 10.0 }
          SnapBtn { Layout.fillWidth: true; label: "50mm";  accentStyle: root.jogStep === 50.0; onClicked: root.jogStep = 50.0 }
        }
        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn { Layout.fillWidth: true; label: "BED Y+"; onClicked: root.jog("Y", root.jogStep) }
          SnapBtn { Layout.fillWidth: true; label: "HOME";   accentStyle: true; onClicked: root.sendGcode("G28", "G28") }
          SnapBtn { Layout.fillWidth: true; label: "ARM Z+"; onClicked: root.jog("Z", root.jogStep) }
        }
        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn { Layout.fillWidth: true; label: "HEAD X-"; onClicked: root.jog("X", -root.jogStep) }
          SnapBtn { Layout.fillWidth: true; label: "HEAD X+"; onClicked: root.jog("X", root.jogStep) }
          SnapBtn { Layout.fillWidth: true; label: "ARM Z-";  onClicked: root.jog("Z", -root.jogStep) }
        }
        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn { Layout.fillWidth: true; label: "BED Y-";  onClicked: root.jog("Y", -root.jogStep) }
          SnapBtn { Layout.fillWidth: true; label: "Z -0.02"; accentStyle: true; onClicked: root.nudgeZOffset(-0.02) }
          SnapBtn { Layout.fillWidth: true; label: "Z +0.02"; accentStyle: true; onClicked: root.nudgeZOffset(0.02) }
        }
        RowLayout {
          width: parent.width
          spacing: Style.space(4)
          SnapBtn { Layout.fillWidth: true; label: "PARK";   onClicked: root.sendGcode("G90\nG0 X0 Y340 F3600", "Park bed fwd") }
          SnapBtn { Layout.fillWidth: true; label: "CENTER"; onClicked: root.sendGcode("G90\nG0 X160 Y175 F3600", "Center bed") }
          SnapBtn { Layout.fillWidth: true; label: "Z 150";  onClicked: root.sendGcode("G90\nG0 Z150 F1200", "Lift Z 150mm") }
          SnapBtn { Layout.fillWidth: true; label: "FREE";   onClicked: root.sendGcode("M84", "Steppers off") }
        }
        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn { Layout.fillWidth: true; label: "LOAD";      accentStyle: true; onClicked: root.filamentOp("load") }
          SnapBtn { Layout.fillWidth: true; label: "UNLOAD";    dangerStyle: true; onClicked: root.filamentOp("unload") }
          SnapBtn { Layout.fillWidth: true; label: "PURGE +15"; onClicked: root.filamentOp("purge") }
        }
        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn { Layout.fillWidth: true; label: "HEAT 240°C"; onClicked: root.sendGcode("M104 S240", "Nozzle 240°C") }
          SnapBtn { Layout.fillWidth: true; label: "COOL NOZ";   onClicked: root.sendGcode("M104 S0", "Nozzle OFF") }
        }
      }

      // TAB 2: QUICK G-CODE MACROS
      Column {
        width: parent.width
        spacing: Style.space(6)
        visible: root.activeTab === 2

        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn { Layout.fillWidth: true; label: "M105 TEMPS"; onClicked: root.sendGcode("M105", "M105") }
          SnapBtn { Layout.fillWidth: true; label: "M114 POS";   onClicked: root.sendGcode("M114", "M114") }
        }
        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          SnapBtn { Layout.fillWidth: true; label: "M420 S1 ON"; accentStyle: true; onClicked: root.sendGcode("M420 S1", "M420 S1") }
          SnapBtn { Layout.fillWidth: true; label: "M420 V MESH"; onClicked: root.sendGcode("M420 V", "M420 V") }
        }
        SnapBtn {
          width: parent.width
          label: "DISABLE STEPPERS (M84)"
          onClicked: root.sendGcode("M84", "M84")
        }
      }

      // Bottom status line
      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: root.lastAction + " · " + root.hostUrl.replace(/^https?:\/\//, "")
        color: Commons.Color.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }
  }
}
