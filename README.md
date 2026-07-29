# BT Manager

BT Manager is a native macOS menu-bar utility for discovering, pairing, connecting,
and disconnecting Bluetooth Classic devices through Apple's public `IOBluetooth`
framework.

## Phase 1

- Menu-bar popover and resizable full window
- Paired-device listing
- 10-second nearby-device discovery
- Secure Simple Pairing confirmation and passkey display
- Connect and disconnect actions
- Bluetooth permission declaration and sandbox entitlement
- Direct link to macOS Bluetooth Settings

## Build

Open `BT Manager.xcodeproj` in Xcode, select the **BT Manager** scheme, choose
**My Mac**, and run. The first discovery attempt may trigger macOS's Bluetooth
permission prompt.

Legacy devices that require an entered PIN are intentionally redirected to System
Settings in this first release. Numeric comparison and keyboard passkey workflows
are supported in-app.
