# AudioForge — CLAUDE.md

## What This Is

A personal macOS audio utility combining the features of:
- **SoundSource** — per-app volume + EQ control
- **Audio Hijack** — tap and record any app's audio stream  
- **Loopback** — virtual audio devices and routing

This is for personal use only. No App Store, no sandbox. Target: macOS 14.2+ (Sonoma).
Distribute as a notarized but unsandboxed `.app`.

---

## Tech Stack

| Layer | Technology |
|---|---|
| UI | SwiftUI |
| Audio engine | AVAudioEngine, CoreAudio (Swift bridging) |
| Process enumeration | CoreAudio `kAudioHardwarePropertyProcessObjectList` |
| App tapping | `AudioHardwareCreateProcessTap` (macOS 14.2+) |
| Per-app volume | `kAudioProcessPropertyVolume` |
| Virtual devices | HAL Audio Server Plugin (C++) |
| App ↔ Plugin IPC | XPC (named service) |
| Plugin installer | SMJobBless privileged helper |
| Build | Xcode 15+, Swift 5.9+, C++17 for HAL plugin |

---

## Project Structure

```
AudioForge/
├── CLAUDE.md                        ← you are here
├── AudioForge.xcodeproj/            ← Xcode project (create via Xcode, stubs here)
│
├── AudioForge/                      ← Main app target
│   ├── App/
│   │   ├── AudioForgeApp.swift      ← @main entry, environment setup
│   │   └── AppState.swift           ← ObservableObject global state
│   ├── Views/
│   │   ├── ContentView.swift        ← Tab container
│   │   ├── MixerView.swift          ← Per-app faders (SoundSource)
│   │   ├── RoutingView.swift        ← Patch bay (Loopback)
│   │   └── RecorderView.swift       ← Capture sessions (Audio Hijack)
│   ├── Engine/
│   │   ├── ProcessEnumerator.swift  ← List running audio processes
│   │   ├── TapManager.swift         ← CATap lifecycle (create/destroy)
│   │   ├── AppAudioChain.swift      ← Per-app AVAudioEngine effects chain
│   │   ├── VirtualDeviceClient.swift← XPC client → HAL plugin
│   │   ├── RecordingSession.swift   ← AVAudioFile recording
│   │   └── BoostEngine.swift        ← System-wide gain > 1.0
│   └── Helpers/
│       ├── PluginInstaller.swift    ← Install HAL .driver on first run
│       └── CoreAudioExtensions.swift← Swift wrappers for ugly C APIs
│
├── AudioForgeHAL/                   ← HAL Audio Server Plugin target (C++)
│   ├── Plugin/
│   │   ├── PlugIn.cpp / PlugIn.h    ← HAL plugin entry points
│   │   ├── Device.cpp / Device.h    ← Virtual device implementation
│   │   ├── Stream.cpp / Stream.h    ← Audio stream handling
│   │   └── RingBuffer.h             ← Lock-free audio ring buffer
│   ├── XPC/
│   │   └── XPCServer.mm             ← Receive audio from main app via XPC
│   └── Info.plist                   ← CFPlugIn metadata
│
└── Shared/
    ├── AudioForgeXPC.swift           ← XPC protocol (both targets import)
    ├── AudioForgeModels.swift        ← Shared data types (AudioProcess, Route, etc.)
    └── Constants.swift               ← XPC service name, bundle IDs, etc.
```

---

## Build Phases

Work through these phases in order. Each phase is independently functional.

### Phase 1 — Process Mixer (no HAL needed)
**Goal:** SwiftUI app that lists all audio-producing processes with volume faders.

Files to implement:
- `ProcessEnumerator.swift` — use `kAudioHardwarePropertyProcessObjectList`, map PIDs to app names
- `AppState.swift` — `@Published var audioProcesses: [AudioProcess]`
- `MixerView.swift` — list of rows with app icon, name, volume slider (0–150%)
- `CoreAudioExtensions.swift` — Swift-friendly wrappers for `AudioObjectGetPropertyData`

Key CoreAudio calls:
```swift
// Enumerate processes
kAudioHardwarePropertyProcessObjectList  // on kAudioObjectSystemObject

// Per-process volume
kAudioProcessPropertyVolume              // settable AudioObjectProperty
```

**Acceptance:** Sliders visible for Spotify, Chrome, etc. Moving slider changes their volume.

---

### Phase 2 — Process Tap + Recording
**Goal:** Tap any app's audio stream and record it to a file.

Files to implement:
- `TapManager.swift` — `AudioHardwareCreateProcessTap`, manage tap lifecycle
- `AppAudioChain.swift` — bridge tap → AVAudioSourceNode → AVAudioEngine graph
- `RecordingSession.swift` — start/stop recording to `.m4a` via AVAudioFile + ExtAudioFile
- `RecorderView.swift` — list of tappable apps, record button, output file path picker

Key API:
```swift
// macOS 14.2+
AudioHardwareCreateProcessTap(&tapDescription, &tapObjectID)
// CATapDescription.muteBehavior = .unmuted  ← don't silence original app
```

**Acceptance:** Can record Spotify output to a file while it keeps playing normally.

---

### Phase 3 — Effects Chain + Boost
**Goal:** Per-app EQ, compression, and volume boost beyond 100%.

Files to implement:
- `AppAudioChain.swift` (extend) — add `AVAudioUnitEQ` (10 band), `AVAudioUnitEffect` compressor, `AVAudioMixerNode` with outputVolume > 1.0
- `BoostEngine.swift` — system-wide gain node that all chains feed into before real output
- `MixerView.swift` (extend) — expandable EQ panel per app row

Notes:
- `gainNode.outputVolume` accepts values above 1.0 for boost (clipping is the user's problem)
- Use `kAudioUnitSubType_DynamicsProcessor` for compressor to prevent harsh clipping
- EQ band gains in dB, range typically -24 to +24

**Acceptance:** Spotify boosted to 150% volume with bass shelf applied.

---

### Phase 4 — HAL Virtual Device + Routing
**Goal:** Create virtual audio devices and route tapped streams through them.

This is the gnarly C++ phase. Reference implementations to study:
- https://github.com/kyleneideck/BackgroundMusic (full HAL plugin)
- Apple's NullAudio HAL sample (in CoreAudio SDK samples)
- https://github.com/mattingalls/Soundflower (older but instructive)

Files to implement:
- `AudioForgeHAL/Plugin/` — full HAL plugin (see skeleton stubs)
- `AudioForgeHAL/XPC/XPCServer.mm` — receive PCM audio from main app
- `VirtualDeviceClient.swift` — send audio to HAL plugin via XPC
- `RoutingView.swift` — visual patch bay UI
- `PluginInstaller.swift` — install `.driver` to `/Library/Audio/Plug-Ins/HAL/`

Installation flow:
1. App launches → checks if plugin exists at HAL path
2. If not → prompt user → SMJobBless privileged helper copies it → restart coreaudiod
3. Virtual devices appear in System Settings → Sound

**Acceptance:** "AudioForge Virtual Out" appears as an output device. Routing Spotify → that device works.

---

## Key Data Models (Shared/AudioForgeModels.swift)

```swift
struct AudioProcess: Identifiable {
    let id: AudioObjectID
    let pid: pid_t
    let name: String
    let bundleID: String?
    let icon: NSImage?
    var volume: Float          // 0.0 – 2.0 (>1.0 = boost)
    var isMuted: Bool
    var isTapped: Bool
}

struct AudioRoute {
    let id: UUID
    var sourceProcess: AudioProcess?
    var sourceDevice: AudioDeviceID?
    var destinationDevice: AudioDeviceID
    var effectsChain: EffectsChainConfig
}

struct EffectsChainConfig {
    var eqBands: [EQBand]       // 10 bands
    var compressorEnabled: Bool
    var gainBoost: Float         // multiplier, 1.0 = unity
}

struct EQBand {
    let index: Int
    var frequency: Float
    var gain: Float              // dB
    var bandwidth: Float
    var isEnabled: Bool
}
```

---

## Important Notes for Claude Code

1. **No sandbox** — entitlements file should have `com.apple.security.app-sandbox = false`
2. **Hardened runtime yes, sandbox no** — needed for notarization but won't restrict CoreAudio
3. **`AudioHardwareCreateProcessTap` requires macOS 14.2+** — add availability checks
4. **HAL plugin is a separate Xcode target** — type: `Bundle`, installs to HAL path
5. **XPC service name** is defined in `Shared/Constants.swift` as `com.yourname.audioforge.hal`
6. **coreaudiod restart** after plugin install: `launchctl kickstart -k system/com.apple.audio.coreaudiod`
7. **Process tap mute behavior** — always set `.unmuted` unless the UI explicitly wants to replace the output
8. **Ring buffer in HAL plugin** — must be lock-free (no mutexes on audio thread). Use atomic read/write head indices.
9. **All AVAudioEngine work on main app side** — HAL plugin is just a PCM pass-through device
10. **App icons for processes** — use `NSRunningApplication(processIdentifier: pid)?.icon`

---

## Entitlements (AudioForge.entitlements)

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" ...>
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <false/>
    <key>com.apple.security.cs.allow-unsigned-executable-memory</key>
    <true/>
</dict>
</plist>
```

---

## Starting Command for Claude Code

```
implement Phase 1 per CLAUDE.md — ProcessEnumerator, AppState, MixerView with working per-app volume faders. Use CoreAudio directly, no third party libs. Build must compile cleanly for macOS 14.2+ target.
```
