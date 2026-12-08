# OmaSnap Bar Plugin (`kewk.omasnap`)

Native [Omarchy](https://omarchy.org) Shell bar widget and faceplate-proportioned popup card for **[OmaSnap](https://github.com/KewkLW/omasnap)** (Snapmaker 2.0 A350).

## Screenshots

### Top Bar Indicator (`󰐫 Nozzle°/Bed°` + live print `%`)
![OmaSnap Bar Widget](screenshots/bar-widget.png)

### Faceplate Popup Card
![OmaSnap Popup Card](screenshots/popup-card.png)

## Features
- **Live Bar Indicator:** Displays 3D printer glyph + live Nozzle/Bed temps (and `%` progress while printing) straight from `http://192.168.1.109:8081/status`.
- **Left-Click Popup Card:** Full Omarchy-themed control panel (`PRINT`, `CTRL` jog + Z-babystep, `G-CODE` macros), live XYZ coordinates, and a Live Goal + Progress Bar (`HEATING BED` → `HEATING NOZZLE` → `PRINTING`).
- **Right-Click:** Instantly syncs your active Omarchy desktop `colors.toml` theme to the physical Snapmaker faceplate.

## Install
```bash
omarchy plugin add https://github.com/KewkLW/omasnap-plugin.git --enable
omarchy bar put kewk.omasnap --section right
```

## Related
- Main faceplate OS & bare-metal Rust project: **[KewkLW/omasnap](https://github.com/KewkLW/omasnap)**
