# Soma

<p align="center">
  <img src="assets/icon.png" alt="Soma app icon" width="128" height="128">
</p>

A macOS and iOS app that controls Samsung (Tizen) and LG (webOS) Smart TVs
over the local network, using each TV's own WebSocket remote protocol: no
cloud, no third-party service, no account required. The TV shows an
authorization prompt on first connection, and from then on the app can send
remote-control commands to it.

Soma lives in the macOS menu bar (top-right) and has a main window for
configuration and device selection.

## Status

- **Mac** (`macos/`): menu-bar remote with a full configuration window.
- **iOS** (`ios/`): SwiftUI mobile remote (iPhone/iPad), same core and design.
- **SomaCore** (`SomaCore/`): the shared, platform-agnostic Swift package
  both apps depend on.

> The device running Soma and the TV must be on the same local network.

## Supported TVs

- **Samsung** (Tizen): manual IP entry, WebSocket remote-control protocol.
- **LG** (webOS): manual IP entry or SSDP network scan, webOS's
  register/`ssap://` protocol plus its separate pointer/button socket.

## Features

- Navigation: up, down, left, right and OK.
- System: Home, Back, Menu, Play/Pause and Exit.
- Volume: up, down and mute.
- Channels: channel up/down, list, and direct number entry.
- Sources: TV, HDMI 1–4 and the source menu (Samsung; not yet on LG).
- Apps: YouTube, Netflix, Prime Video, Disney+, HBO Max and Spotify.
- Text input sent to the TV's focused field.
- Network scan (SSDP) to find LG TVs, alongside manual IP entry.
- Automatic reconnection with backoff if the connection drops.
- Multiple TVs: stores brand, IP, MAC, pairing credential and transport per device.
- Wake-on-LAN to power the TV on.
- Sleep timer with a countdown to power it off.
- Configurable global keyboard shortcuts (volume, mute, channel…) on macOS.
- Arrow-key control while the window is focused.
- Clear connection, authorization and error states.

When a feature isn't supported by a given TV brand or model, Soma shows a
message instead of failing silently.

## Architecture

```
SomaCore/                      Shared Swift package (macOS + iOS)
  Sources/SomaCore/
    Models/     TVDevice, TVBrand, RemoteCommand, RemoteKey, TVApp, ConnectionState
    Services/   TVClient (protocol), SamsungTVClient, LGTVClient,
                WebSocketTransport, SSDPDiscovery, DeviceStore, WakeOnLAN, SleepTimer
    ViewModels/ TVControllerViewModel (state and logic)
  Tests/SomaCoreTests/  Unit tests against a fake WebSocketTransport

macos/Soma/ and ios/Soma/       Per-platform apps, each depending on SomaCore
  Models/     HotKeys (macOS-only)
  Services/   SettingsStore, GlobalHotKeyManager, MacHotKeyCoordinator (macOS-only),
              SoundEffects, SpeechDictator
  Views/      ContentView, RemoteControlView, DevicesView, SettingsView,
              MenuBarView (macOS) / RootView (iOS) and Components/ (D-pad, buttons, etc.)
```

Native macOS/iOS Swift APIs only (SwiftUI, Network/POSIX, Carbon for macOS
global hotkeys). No external dependencies.

`TVControllerViewModel` talks to whichever `TVClient` matches the selected
device's `TVBrand` (`SamsungTVClient` or `LGTVClient`) — it never references
a brand-specific type directly. Global keyboard shortcuts are macOS-only, so
they live outside `SomaCore` in a small `MacHotKeyCoordinator` that the
macOS app composes alongside the shared view model; iOS has no equivalent.

## Build

macOS:

```
cd macos
xcodebuild -project Soma.xcodeproj -scheme Soma -configuration Debug build
```

iOS (simulator):

```
cd ios
xcodebuild -project Soma.xcodeproj -target Soma -sdk iphonesimulator build
```

SomaCore tests:

```
cd SomaCore
swift test
```

Or open the respective `.xcodeproj` in Xcode and press ▶.
