# Le Métacarpe

**Le Métacarpe** turns your iPhone into a **MIDI expression controller** — an instrument
with no keys. It doesn't play notes; it plays *gestures*. Tilt, touch pressure, and an XY
pad become MIDI Control Change (CC) messages that stream into a Mac DAW over **Network
MIDI** or **Bluetooth MIDI**.

The surprising heart of it is **CoreMIDI**: the phone creates a *virtual MIDI source*
(`MIDISourceCreate`) so a DAW sees it as a MIDI input device, plus an output port that
fans messages to every destination. It flips on the AppleMIDI network session
(`MIDINetworkSession.default().isEnabled`) and offers Bluetooth-LE MIDI pairing
(`CABTMIDICentralViewController`) — so a phone becomes a control surface no one packaged
as one.

## The instrument

- **XY performance pad** — X drives one CC, Y another, and finger **pressure**
  (`UITouch.force`) a third, all at once. A glowing puck grows with force.
- **Tilt** — CoreMotion device attitude (roll + pitch) drives two more CCs, live, even
  when your finger's off the pad.
- **Assignable faders & knobs** — knurled, glowing, each mapped to its own CC.
- **MIDI learn** — every control has a settable **CC number**, **MIDI channel**,
  **smoothing** (one-pole filter), and **inversion**.
- **Patchs (presets)** — named control layouts saved on-device with SwiftData;
  create, duplicate, rename, activate.
- **Moniteur** — a live MIDI activity monitor with raw hex bytes, like real gear.
- **Panic** — all-notes-off + reset-controllers across all 16 channels.

## Design

A modular-synth / control-surface identity: a dark anodized panel, patch-cable accents
(amber, teal, magenta), knurled knobs, engraved monospaced legends, and CC values that
glow like LEDs.

## Reaching a DAW

- **Network MIDI (recommended):** on the Mac, open **Audio MIDI Setup → MIDI Studio →
  Network** (the globe icon), and in *MIDI Network Setup* connect to the "Le Métacarpe"
  session that appears. The phone advertises itself over Bonjour (`_apple-midi._udp`).
- **Bluetooth MIDI:** tap **Bluetooth** on the surface to pair a BLE-MIDI peripheral.
  *Requires a real device — the Simulator has no Bluetooth radio.*

The app is fully demoable with nothing connected: the surface, meters, and monitor all
run, and sends to no destination are safe no-ops. It never crashes for lack of hardware.

## Build

```
cd ~/Claude/apps/le-metacarpe
xcodegen generate
xcodebuild -project LeMetacarpe.xcodeproj -scheme LeMetacarpe -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
xcodebuild -project LeMetacarpe.xcodeproj -scheme LeMetacarpe -destination 'generic/platform=iOS' build CODE_SIGNING_ALLOWED=NO
```

iOS 27 SDK (`IPHONEOS_DEPLOYMENT_TARGET 26.0`), universal iPhone + iPad. Team 9WZ66DZ69J,
bundle `com.jac.LeMetacarpe`.

© 2026 Jacques Gautreau
