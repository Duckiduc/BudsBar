# BudsBar

A native macOS menu bar app for controlling Samsung Galaxy Buds3 Pro.

Samsung has no Mac app for the Buds. BudsBar connects to them over Bluetooth and puts the
main settings one click away in the menu bar.

## Features

- Battery for each earbud and the case, with charging and in-ear status
- Noise control: Off, ANC, Ambient, Adaptive (the menu bar icon shows the current mode)
- Blade light style: Steady, Blinking, Fade, plus turning the lights off
- Equalizer presets
- Find my earbuds (loud beep and light show)
- Lock touch controls
- Launch at login
- Reconnects automatically when the buds connect to the Mac
- Debug window with a live message log and a raw message sender

### Known limitation

The lights can be **turned off** from the Mac but not **on**. The buds ignore every "on"
command tried so far, so to show them, pinch and hold both earbuds while they're out of the
case. Details are in [`re/lights.md`](re/lights.md).

## Requirements

- macOS 27 or later
- Xcode 27 or later to build
- Galaxy Buds3 Pro paired with the Mac in System Settings → Bluetooth

Other Galaxy Buds models use a similar protocol but haven't been tested.

## Building

1. Clone the repo and open `BudsBar.xcodeproj` in Xcode.
2. Set up signing. Create `Config/Signing.local.xcconfig` containing:
   ```
   DEVELOPMENT_TEAM = <your team ID>
   ```
   Find your team ID in Xcode → Settings → Accounts. Git ignores this file, so your team ID
   stays out of the repo. Avoid setting the team in Xcode's Signing & Capabilities tab, because
   that writes it into the project file.
3. Press ⌘R. Allow Bluetooth access when macOS asks.

Building from the command line:

```sh
xcodebuild -project BudsBar.xcodeproj -scheme BudsBar -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/BudsBar.app
```

## How it works

The buds expose a serial channel (RFCOMM) over classic Bluetooth. BudsBar opens it with
`IOBluetooth` and exchanges small binary messages:

```
FD | header (2 bytes, LE) | message ID | payload | CRC-16/XMODEM (2 bytes, LE) | DD
```

| Path | Contents |
|---|---|
| `BudsBar/Protocol/` | Message framing, CRC, message IDs, state parsing, command builders. No Bluetooth code. |
| `BudsBar/BudsConnection.swift` | Finds the paired buds, opens the RFCOMM channel, reads and writes |
| `BudsBar/BudsModel.swift` | App state and actions |
| `BudsBar/MenuView.swift`, `DebugView.swift` | The UI |
| `re/lights.md` | Protocol notes for the blade lights and touch controls |

## Credits

The protocol knowledge here builds on
[**GalaxyBudsClient**](https://github.com/timschneeb/GalaxyBudsClient) by Tim Schneeberger
and contributors, an unofficial cross-platform manager for Galaxy Buds. Its documentation of
message IDs, framing and the macOS Bluetooth quirks made this project possible. BudsBar is
licensed under the same license.

The Buds3 Pro light and touch control details were worked out independently by testing on
real hardware, for interoperability.

## Disclaimer

BudsBar is an independent project. It is not affiliated with, endorsed by, or sponsored by
Samsung. "Samsung" and "Galaxy Buds" are trademarks of Samsung Electronics Co., Ltd. The
repo contains no Samsung code or files.

Use at your own risk. BudsBar only sends the messages listed in the source, but sending
unknown messages to the buds could change settings unexpectedly.

## License

[GNU General Public License v3.0](LICENSE), the same license as GalaxyBudsClient.
