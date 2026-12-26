# Buds3 Pro blade lights: protocol notes

Found by observing the official Android companion app's behavior and by testing on a
pair of Galaxy Buds3 Pro, for interoperability. No Samsung code is included in this repo.

## Message 0x90: touch controls, light style, quick launch

The Buds3 Pro uses a **10-byte** payload in both directions:

| idx | value |
|---|---|
| 0 | touchControls (master switch; 0 = touch locked) |
| 1 | pinch |
| 2 | doublePinch |
| 3 | triplePinch |
| 4 | pinchAndHold |
| 5 | callsPinch |
| 6 | callsPinchAndHold |
| 7 | swipe |
| 8 | **light style**: 1 = Steady, 2 = Blinking, 3 = Fade |
| 9 | quick launch |

- Flags are 1 = on, 0 = off.
- The buds reply `0x42 [0x90, applied 10 bytes]`, which shows what they actually stored.
- Light style 0 is rejected (the value stays as it was).
- Another 12-byte layout exists for other models. The Buds3 Pro acknowledges it but ignores its light value.
- The style only applies when the lights are shown: pinch and hold both earbuds out of the
  case, open or close the case, or pair.

## Extended status (0x61)

- Byte 10 holds the touch flags as bits: `0x01` pinchAndHold, `0x02` triplePinch,
  `0x04` doublePinch, `0x08` pinch, `0x10` callsPinch, `0x20` callsPinchAndHold,
  `0x40` swipe, `0x80` touchControls.
- The light style is **not** in extended status. The tail is
  `... adaptiveVolume, quickLaunch, sirenDetect, adaptSound, version(3)`.
  GalaxyBudsClient's "LightingControl" field there is a mislabel.

## Lights on/off (0x8E)

- Buds → host: `8E 01` when the lights are switched on by pinch and hold, `8E 00` when switched off.
- Host → buds: `8E 00` turns the lights off.
- No "on" payload works. Tried `01`, `02`, `01 01`, `01 02`, `01 00`, and the same with the
  header's type flag set. The buds answer each with `8E [t] 00`. Turning the lights on is only
  possible on the buds themselves.
- Echoing the buds' own pinch-and-hold report back to them does nothing.

## Find My Earbuds (0xA0 / 0xA1)

- `A0` starts a loud beep plus a light show (not the chosen style). The buds report `8E 00`.
- `A1` stops it. `A2 01 01` (mute both) also ends both the beep and the lights, so there's no
  silent way to turn the lights on.
