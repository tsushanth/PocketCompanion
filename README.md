# Pocket Companion

A SwiftUI iOS demo addressing four of the top complaints in [Pocket
(YC W26)](https://www.ycombinator.com/companies/pocket) App Store reviews:

1. **"Sync is wonky"** — recordings sit on the device until I open the app
2. **"Did it actually record?"** — opaque feedback during a session
3. **"Slow transcription"** — server-only Whisper pipeline, no on-device draft
4. **"No share-to-Reminders or auto-email"** — bulk-export only

The iOS-side wiring would plug directly into the real Pocket BLE service
when the characteristic layout is shared — the only file that should change
is `MockPocketPeripheral` → `ConnectedPocketPeripheral`.

## What's in the build

### Live Activity + Dynamic Island — [`PocketCompanionLiveActivity/`](PocketCompanionLiveActivity/)
"**Recording · 0:14 · Pocket connected**" the moment the side button is
pressed. Pulsing red dot, byte counter, on-device transcript preview
streaming below. Solves the "did it record?" anxiety reviewers explicitly
mention. Three Dynamic Island presentations (minimal / compact / expanded)
keep the session in view while the user works in another app.

### Background BLE drain — [`PocketCompanion/Bluetooth/`](PocketCompanion/Bluetooth/)
`PocketPeripheral` protocol abstracts the BLE source. `MockPocketPeripheral`
simulates the two real scenarios:
- **Live recording**: button press → 24 chunks streamed every 250 ms
- **Backlog drain**: 40 chunks burst-delivered when the phone is in range
  again — the case where reviewers say "audio playback requires device
  download before listening"

The host app declares `UIBackgroundModes: bluetooth-central + processing`
and a `BGTaskScheduler` identifier so the drain continues without the app
in foreground. The protocol + chunk-callback shape is exactly what a real
`CBPeripheralDelegate` consumer needs.

### On-device transcript draft — [`PocketCompanion/Whisper/TranscriptService.swift`](PocketCompanion/Whisper/TranscriptService.swift)
Each chunk feeds into a draft transcript that's surfaced in the Live
Activity preview line and in the session detail view, marked **"On-device
draft"** until the server returns the canonical summary (marked **"Final"**).

The demo uses a deterministic word generator so the UI is fully exercisable
without bundling a 200 MB model. The production swap target — [WhisperKit
`small.en`](https://github.com/argmaxinc/WhisperKit) — is documented at
the top of the file. Drop-in replacement.

### Share + action items — [`PocketCompanion/Views/SessionDetailView.swift`](PocketCompanion/Views/SessionDetailView.swift)
Session detail surfaces:
- Draft transcript (immediate, on-device)
- Server summary (lands ~1.5 s after session ends)
- Three concrete action items
- Big share button → `UIActivityViewController` with the summary +
  action items pre-formatted, so a tap goes to Mail / Messages / Apple
  Reminders / Slack URL scheme without retyping

## Map to reviewer complaints

| Complaint | This demo |
|---|---|
| "Sync is wonky" | Background BLE chunked drain via `bgProcessing` + bluetooth-central background modes |
| "Did it record?" | Live Activity + Dynamic Island with pulsing indicator, byte counter, transcript preview |
| "Slow transcription" | `TranscriptService` draft path runs immediately on every chunk — WhisperKit hook documented |
| "Auto-email / Reminders" | Share sheet with summary + action items in one tap |

## How to plug in the real Pocket BLE service

The `PocketPeripheral` protocol describes the surface the rest of the app
consumes. The current implementation (`MockPocketPeripheral`) drives it
manually for the demo. A real implementation (`ConnectedPocketPeripheral`,
not yet written) would:

```
class ConnectedPocketPeripheral: NSObject, CBPeripheralDelegate, PocketPeripheral {
    // CBCentralManager scans for the Pocket service UUID
    // On connect, discover characteristics (audio-notify, button-event, battery)
    // Subscribe to the audio-notify characteristic
    // Each notify → assemble into AudioChunk → delegate?.peripheral(_, didReceive:)
    // button-event press → delegate?.peripheralDidStartSession(_)
    // button-event release-long → delegate?.peripheralDidEndSession(_, durationSec:)
}
```

Hand me the service / characteristic UUIDs and that file ships in a day.

## Run locally

```sh
xcodegen generate
open PocketCompanion.xcodeproj
# Cmd+R on iPhone simulator
```

Tap **Press to record** to simulate a button press. Tap **Drain backlog**
to simulate the post-reconnect catch-up flow.

## Stack

iOS 17 · Swift 5.9 · SwiftUI · ActivityKit · Core Bluetooth (mocked) ·
BGTaskScheduler · WidgetKit · no third-party deps

## Who built this

Sushanth Tiruvaipati. Solo iOS dev with 15+ App Store apps shipped. Three
of them are the same shape as Pocket — wearable / always-listening audio
capture + transcription + summarization:

- **[Audexa](https://apps.apple.com/us/app/audexa-ai-radio/id6748062697)** — background audio + Live Activities + AVAudioEngine
- **ScribeAI** — capture → Whisper → Claude summarization
- **MeetingMind** — wearable-recorder pattern, APNs + push-driven Live Activities

If the iOS app is the bottleneck on review sentiment + viral share, this
is the layer I'd ship for real.
