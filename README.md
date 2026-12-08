# OmaSnap Bar Plugin (`kewk.omasnap`)

Native [Omarchy](https://omarchy.org) Shell bar widget and faceplate-proportioned popup card — **a companion desktop tool for [OmaSnap](https://github.com/KewkLW/omasnap)** (the safe, zero-brick-risk Omarchy touchscreen shell for the **Snapmaker 2.0 A350**).

> [!NOTE]
> This plugin talks to the OmaSnap HTTP API (`:8081`) running on your Snapmaker 2.0 touchscreen. Install **[KewkLW/omasnap](https://github.com/KewkLW/omasnap)** on your faceplate first!

## Screenshots

### Top Bar Indicator (`󰐫 Nozzle°/Bed°` + live print `%`)
![OmaSnap Bar Widget](screenshots/bar-widget.png)

### Faceplate Popup Card
![OmaSnap Popup Card](screenshots/popup-card.png)

## Features
- **Live Bar Indicator:** Displays 3D printer glyph + live Nozzle/Bed temps (and `%` progress while printing) straight from OmaSnap's `:8081/status` API.
- **Left-Click Popup Card:** Full Omarchy-themed control panel (`PRINT`, `CTRL` jog + live stream Z-offset babystepping, `G-CODE` macros), live XYZ coordinates, and a Live Goal + Progress Bar (`HEATING BED` → `HEATING NOZZLE` → `PRINTING`).
- **Right-Click:** Syncs your active Omarchy desktop theme directly to the physical Snapmaker faceplate over HTTP (`POST /theme`) — no external scripts or shell commands required.

## Install
```bash
omarchy plugin add https://github.com/KewkLW/omasnap-plugin.git --enable
omarchy bar put kewk.omasnap --section right
```

## Configuration
Point the widget at your Snapmaker 2.0 faceplate's OmaSnap address (`:8081`) by creating `~/.config/omasnap/host`:
```bash
mkdir -p ~/.config/omasnap
echo "http://<your-snapmaker-ip>:8081" > ~/.config/omasnap/host
```
The plugin watches `~/.config/omasnap/host` live (no shell restart needed). You can also override it via the `OMASNAP_HOST` environment variable (defaults to `http://snapmaker.local:8081`).

## Related Repositories
- **[KewkLW/omasnap](https://github.com/KewkLW/omasnap)** — Safe, zero-brick-risk side-by-side OmaSnap faceplate shell (daily driver)
- **[KewkLW/omasnap-os](https://github.com/KewkLW/omasnap-os)** — Experimental bare-metal Rust OS for Snapmaker 2.0 *(untested, awaiting spare touchscreen)*

## License
[MIT](LICENSE)
