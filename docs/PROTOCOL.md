# LEDDMX BLE Protocol

Byte-level reference for the generic **LEDDMX-00 / LEDDMX-03** Bluetooth LE LED controller
(sold under many names; paired with the **"LED LAMP"** phone app).

This was reverse-engineered and verified against a real `LEDDMX-03` unit, cross-referenced
with [user154lt/LEDDMX-00](https://github.com/user154lt/LEDDMX-00). Some controllers in this
family differ slightly (see [Power](#power)).

## GATT

| | UUID |
|---|---|
| Service | `0000ffe0-0000-1000-8000-00805f9b34fb` (`FFE0`) |
| Write characteristic | `0000ffe1-0000-1000-8000-00805f9b34fb` (`FFE1`) |
| Advertised name | starts with `LEDDMX` |

- Write with **Write Without Response**.
- The characteristic is an HM-10-style UART bridge (reading it returns the module default
  `hello`); the frames below are interpreted by the MCU behind it.
- Only **one** central may be connected at a time.

## Frame format

Every command is a fixed 8- or 9-byte frame:

```
7B  FF  <cmd>  <data...>  BF
│   │    │       │         └─ footer 0xBF
│   │    │       └─ command-specific data, unused bytes = 0xFF
│   │    └─ command byte
│   └─ 0xFF
└─ header 0x7B          ⚠ note 7B/BF, NOT the common 7E/EF
```

## Commands

### Power
```
7B FF 04 <on> FF FF FF FF BF
```
- **This unit:** `on = 0x01` (on) / `0x00` (off).
- Some LEDDMX-00 units (per the reference repo) use `0x03` / `0x02` instead. If power does
  nothing, try the other pair.

### Color (RGB)
```
7B FF 07 <R> <G> <B> 00 FF BF
```
- `R G B` are `0x00–0xFF`.
- Send **logical RGB**: the firmware maps to the strip's physical order itself (the test
  unit is GRB hardware but accepts RGB bytes and displays them correctly).

### Brightness
```
7B FF 01 <adj> <pct> 00 FF FF BF
```
- `pct = 0–100` (0x00–0x64), `adj = pct * 32 / 100`.

### White / color temperature
```
7B FF 09 <adj> <t> FF FF FF BF
```
- `t = 0–100`, `adj = t * 32 / 100`.

### Pattern (built-in effect)
```
7B FF 03 <index> FF FF FF FF BF
```
- `index = 0–210`. `0` = Off. See [Pattern list](#pattern-list).

### Pattern speed — *not in the reference repo*
```
7B FF 02 <v> 00 FF FF FF BF
```
- `v = 0–100` (0x00–0x64); higher = faster. Applies to the built-in patterns.
- Discovered by probing command byte `02` (by analogy with the 7E-family speed command)
  and verified live on the test unit. The LEDDMX-00 reference repo does not document it.
- **Practical use:** a gentle pattern (e.g. `84` *Gradual GN/CN*) at very low speed gives a
  smooth on-device crossfade — the reliable alternative to host-streamed fades (see
  [Brightness quantization](#brightness-quantization-gotcha)).

### Sound-reactive (mic / EQ)
```
7B FF 0B <eq> 00 FF FF BF
```
- `eq = 0` turns the mic off; any other value turns it on (selects an EQ mode).

### Custom pattern (color list + mode) — ⚠ unsupported on the test unit
The reference repo documents a custom-pattern feature:
```
color slot   7B <pos> 0E FD <R> <G> <B> <size> BF     (pos: 1-based; size: total colors)
mode         7B FF 13 <mode> FF FF FF FF BF            (modes: GD FD FW FS AC PU FL HO; AC=off)
direction    7B FF 0D <0=fwd|1=rev> FF FF FF FF BF
```
These produced **no effect** on the test `LEDDMX-03` (all 8 mode ordinals swept, both
command orderings) — likely firmware variation. For custom-ish smooth animation, use a
built-in pattern plus the [speed command](#pattern-speed--not-in-the-reference-repo) instead.

## Channel order

The unit reports as a **GRB** strip in the phone app, but the `07` color command takes
**logical RGB** bytes and the firmware remaps internally — verified by sending each byte
in isolation (`byte1→red`, `byte2→green`, `byte3→blue`).

## Brightness quantization (gotcha)

This controller renders brightness with a **coarse internal step**, most noticeable near
full white. Streaming a smooth fade (e.g. cyan→white) from the host visibly *jumps* at that
step regardless of how fine the host steps are — the controller buckets them. Smooth
animation is best left to the controller's own built-in patterns. Host-driven fades should
stay within a single smooth range (the app's breathing fades Cyan ⇄ pale-white, R ≤ 150).

## Pattern list

211 patterns, index `0–210` (`0` = Off). The reference name list is in
[user154lt/LEDDMX-00's `PatternList.kt`](https://github.com/user154lt/LEDDMX-00).
Categories: Rainbow & Solids, Trailing, Streaming, Curtain, Follow Spot, Strobe/Flutter,
Gradual, Horse Race, Run, Flow, Swab.

> ⚠️ **The name↔index mapping varies by firmware.** The list above comes from the
> LEDDMX-00 reference and does **not** fully match the LEDDMX-03 test unit (which also
> deviates on the power bytes and lacks the custom-pattern engine). Treat names as hints
> and verify indices on your own hardware by eye.

## Credits

Protocol cross-referenced with [user154lt/LEDDMX-00](https://github.com/user154lt/LEDDMX-00).
