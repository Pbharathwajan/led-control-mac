# LED Control

A native **macOS menubar app** for controlling generic Chinese Bluetooth LE LED lights —
the kind that advertise as **`LEDDMX-…`** and ship with the **"LED LAMP"** phone app.

No web server, no cloud, no Python runtime — just a tiny SwiftUI menubar app talking
directly to the light over CoreBluetooth.

> The light's BLE protocol isn't publicly documented and the bundled phone app is awful,
> so the protocol here was **reverse-engineered** (see [`docs/PROTOCOL.md`](docs/PROTOCOL.md)).

---

## Features

- 🔌 **Power** on/off
- 🎨 **Color** — native macOS color picker + 12 preset swatches
- ☀️ **Brightness** slider (0–100%)
- 🌡️ **White temperature** slider (warm ↔ cool)
- ✨ **211 built-in patterns** — the controller's native effects, organised into categories,
  plus Previous / Next / Random and a "Popular" shortlist
- 🐇 **Pattern speed slider** — drives an undocumented speed command found by probing;
  one-click "smooth fade" presets pair a gentle pattern with a very low speed for
  flicker-free on-device crossfades
- 🎤 **Sound-reactive** (built-in mic) on/off
- 🌬️ **Custom breathing effect** (host-driven Cyan ⇄ pale-white) — *experimental, see
  [Limitations](#limitations)*
- 🔄 **Auto-connect & auto-reconnect** in the background
- 🚀 **Launch at login** toggle
- Menubar-only (no Dock icon), fully **local**, no account required

## Requirements

- macOS 13 (Ventura) or later
- Xcode / Swift toolchain (to build) — `swift --version` ≥ 5.9
- A compatible light (BLE name starts with `LEDDMX`, GATT service `FFE0` / characteristic `FFE1`)

## Install

```bash
cd swift
./build.sh
```

`build.sh` compiles a release binary, assembles `~/Applications/LED Control.app`
(with the required `NSBluetoothAlwaysUsageDescription` and `LSUIElement` keys), and
ad-hoc–signs it. Then:

```bash
open ~/Applications/"LED Control.app"
```

On first launch macOS will ask for **Bluetooth permission** — click **Allow**. A 💡 icon
appears in the menubar. (You can also open `swift/Package.swift` in Xcode and just hit Run.)

> **Only one Bluetooth connection at a time:** close the "LED LAMP" phone app while using
> this, and vice-versa — these controllers accept a single central.

## Usage

Click the 💡 menubar icon for a panel with Power, Color (+ swatches), Brightness, White
Temperature, Patterns, a Custom-effects menu, Sound-reactive, Launch-at-login, Reconnect,
and Quit. The status dot shows the live connection state.

---

## How it works

```
swift/Sources/LEDControl/
├── LEDControlApp.swift   – @main App; MenuBarExtra(.window); an AppDelegate eagerly
│                           creates the BLEManager at launch so BLE connects immediately
│                           (not lazily on first menu open)
├── BLEManager.swift      – CoreBluetooth central: scans for the LEDDMX peripheral
│                           (by cached UUID, else name prefix), connects, discovers
│                           FFE0/FFE1, writes command frames; plus the breathing engine
├── LEDProtocol.swift     – pure functions that build the 7B…BF command frames
├── Patterns.swift        – the 211 built-in pattern names + category grouping
└── MenuContentView.swift – the SwiftUI menubar UI
```

**Design notes**

- **`MenuBarExtra` with `.menuBarExtraStyle(.window)`** is used so the dropdown can host
  real interactive controls (sliders, the system `ColorPicker`) rather than plain menu items.
- The `BLEManager` is created from an **`NSApplicationDelegateAdaptor`**, not as a view
  `@StateObject`. With a window-style `MenuBarExtra`, a view `@StateObject` is only created
  when the menu is first opened — which would delay the Bluetooth connection until you
  clicked the icon. The app delegate forces eager creation at launch.
- Connection is **persistent** with automatic reconnect; the discovered peripheral's
  identifier is cached in `UserDefaults` for fast reconnection across launches.
- All writes use **write-without-response** to characteristic `FFE1`.

For the full byte-level protocol, see **[`docs/PROTOCOL.md`](docs/PROTOCOL.md)**.

## How it was reverse-engineered

The light only came with a generic phone app, so the protocol was recovered empirically
on macOS using Python + [`bleak`](https://github.com/hbldh/bleak):

1. **Scan** for BLE devices → found `LEDDMX-03-…` (service `FFE0`, characteristic `FFE1`).
2. **Tried the usual generic-LED protocols** (ELK-BLEDOM `7E…EF`, Triones/HappyLighting
   `56…AA`, SP110E 4-byte, JACKYLED) — none worked.
3. Matched the device/app to the **LEDDMX-00/03 family**, whose frame is **`7B…BF`**
   (one hex digit off the common `7E…EF` — which cost hours). Protocol cross-referenced
   against [user154lt/LEDDMX-00](https://github.com/user154lt/LEDDMX-00).
4. Verified each command live, and **corrected** the power bytes for this unit
   (`01`=on / `00`=off, not the documented `03`/`02`) and confirmed RGB channel order.

A fun macOS detail: Python + CoreBluetooth `abort()`s without an `NSBluetoothAlwaysUsage­Description`,
so the early probing ran inside a throwaway `.app` bundle. The shipping app is native Swift,
which sidesteps all of that.

## Limitations

- **Single BLE connection** — the phone app and this app can't both be connected at once.
- **Host-driven fades can stutter.** Cheap controllers like this one quantize brightness
  internally (~32 levels — note the `×32/100` in the protocol), so smoothly *streaming* a
  fade from the Mac visibly jumps at the quantization steps. The experimental breathing
  effect fades **Cyan ⇄ pale-white** to stay in a smoother range, but the reliable path is
  the **"Smooth fades (on-device)" presets**: a gentle built-in pattern (e.g. *Gradual
  GN/CN*) at very low speed, rendered entirely by the controller.
- **Native custom patterns don't work on this firmware.** The LEDDMX-00 reference documents
  a custom color-list + mode engine; all 8 modes were swept on the test unit with no effect.
- macOS only (though `BLEManager`/`LEDProtocol`/`Patterns` are platform-agnostic and would
  port to an iOS/iPadOS target with a different view).

## Credits

- Protocol reference: [**user154lt/LEDDMX-00**](https://github.com/user154lt/LEDDMX-00)
- BLE library used during reverse-engineering: [**bleak**](https://github.com/hbldh/bleak)

## License

[MIT](LICENSE)
