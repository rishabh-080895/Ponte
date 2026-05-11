# Ponte — Real-Time Italian ↔ English Voice Translator

Native iOS SwiftUI app for two-way live voice translation between Italian and English, built for natural family and business conversations.

**The core trick:** Ponte uses one audio session with two different output destinations. Your partner speaks Italian in front of the phone; the translated English plays in your AirPod. You reply in English; the translated Italian plays out of the phone's built-in speaker so your partner — who isn't wearing an earbud — hears it. The app auto-flips direction between turns so you only tap once per reply.

## Requirements

| | |
|---|---|
| **macOS + Xcode** | Xcode 15.2 or newer (iOS 17 SDK). |
| **iPhone** | iOS 17.0+. iPhone 12 or newer recommended. |
| **AirPods / Bluetooth earbuds** | Required to exercise the full two-output routing behavior. |
| **Anthropic API key** | Get one at [console.anthropic.com](https://console.anthropic.com/). |
| **xcodegen** | We check in `project.yml`, not the generated `.xcodeproj`. Install with `brew install xcodegen`. |

## Setup

```bash
cd Ponte

# 1. Paste your Anthropic API key into a local (gitignored) config file
cp Config.xcconfig.example Config.xcconfig
# edit Config.xcconfig — replace sk-ant-REPLACE_ME with your real key

# 2. Generate the Xcode project from project.yml
xcodegen

# 3. Open and build
open Ponte.xcodeproj
```

In Xcode, pick your signing team under **Signing & Capabilities** and run on a real iPhone. The iOS Simulator does not reliably route audio to Bluetooth devices, so routing tests must be performed on hardware.

## How audio routing works (this is the whole ball game)

`Services/AudioSessionManager.swift` configures one `AVAudioSession` with category `.playAndRecord`, mode `.voiceChat`, and options `[.defaultToSpeaker, .allowBluetoothA2DP, .duckOthers, .mixWithOthers]`.

Per turn, the app chooses where the translated audio goes:

- **Italian → English** (`.themToMe`): do not override the route. iOS sends audio to the user's connected Bluetooth output (AirPods) automatically.
- **English → Italian** (`.meToThem`): before the utterance, call `overrideOutputAudioPort(.speaker)` so the partner hears the Italian through the phone's loudspeaker. Immediately after the utterance finishes, call `overrideOutputAudioPort(.none)` to restore normal routing so the next English translation plays in the user's ear again.

The current route is shown in the bottom-right corner of the conversation screen (`🎧 AirPods Pro`, `🔊 Speaker`, or `📱 iPhone`) and updates live as routes change.

## Testing the routing (must pass on a real device)

1. Pair AirPods. Put one in your ear.
2. Launch Ponte. Direction starts on `🇮🇹 → 🇺🇸`.
3. Tap the mic. Say "Buongiorno, come stai?" Tap the mic again to finalize.
4. English translation plays only in the AirPod; the phone's speaker stays silent.
5. The app auto-flips to `🇺🇸 → 🇮🇹`.
6. Tap the mic. Say "Hi, nice to see you." Tap the mic again.
7. Italian translation plays out of the phone's loudspeaker; the AirPod stays silent for this utterance.
8. App auto-flips back to `🇮🇹 → 🇺🇸`.

If either direction plays to the wrong output, open `AudioSessionManager.swift` and verify the `overrideOutputAudioPort` calls run at the right times.

## Personality "skill" folder

The English → Italian translation is biased by a personality profile so the Italian sounds like *you* speaking, not like a generic translator. The profile lives in the app's `Documents/personality/` directory:

```
personality/
├── SKILL.md        required  — voice, register, do/don't
├── vocabulary.md   optional  — preferred Italian phrasings
├── avoid.md        optional  — false cognates and tone traps
└── examples/       optional  — approved translation pairs (*.md)
```

On first launch, defaults are copied from the app bundle (`Ponte/Resources/DefaultPersonality/`). You can edit the profile in-app via **Settings → Edit personality profile**.

Italian → English uses no personality profile — it just conveys meaning naturally.

## Project structure

```
Ponte/
├── project.yml                         xcodegen spec
├── Config.xcconfig.example
├── .gitignore
├── README.md
└── Ponte/
    ├── PonteApp.swift                  @main entry point
    ├── Info.plist
    ├── App/
    │   └── AppState.swift              @Observable state machine + orchestration
    ├── Features/
    │   ├── Conversation/
    │   │   ├── ConversationView.swift
    │   │   ├── BigMicButton.swift
    │   │   ├── TranscriptList.swift
    │   │   └── DirectionToggle.swift
    │   ├── Settings/
    │   │   ├── SettingsView.swift
    │   │   └── PersonalityEditorView.swift
    │   └── Onboarding/
    │       └── PermissionsView.swift
    ├── Services/
    │   ├── AudioSessionManager.swift   ← the critical one
    │   ├── STTService.swift            SFSpeechRecognizer wrapper
    │   ├── TranslationService.swift    Claude API client
    │   ├── TTSEngine.swift             protocol
    │   ├── AppleTTSEngine.swift
    │   ├── ElevenLabsTTSEngine.swift   stretch — v1 stub
    │   ├── PersonalitySkillLoader.swift
    │   └── ReachabilityMonitor.swift
    ├── Models/
    │   ├── TranscriptEntry.swift       @Model (SwiftData)
    │   ├── PersonalityProfile.swift    @Model (v2 cache, unused in v1)
    │   └── ConversationDirection.swift
    └── Resources/
        ├── Assets.xcassets/
        └── DefaultPersonality/         blue-folder reference; ships SKILL.md + vocabulary.md + avoid.md
```

## Testing checklist (spec §Testing checklist)

Verify these on a real iPhone + AirPods before calling a build done:

1. Fresh install → permission prompts appear → granted → conversation screen.
2. AirPods paired, direction `🇮🇹 → 🇺🇸`: speak Italian into the iPhone mic → English plays only in AirPods.
3. Same setup, direction `🇺🇸 → 🇮🇹`: speak English → Italian plays out of the iPhone speaker (AirPods silent for this utterance).
4. Direction auto-flips after each turn.
5. Background the app mid-utterance → audio continues (background mode = audio).
6. Force-quit and relaunch → transcript history still present (SwiftData persisted).
7. Edit `SKILL.md` in the Personality editor → next English → Italian translation reflects the change.
8. Disable WiFi + cellular → mic button disabled with "No connection" message.
9. 30+ second Italian utterance transcribed and translated without truncation.
10. Tap mic twice rapidly → no crash; extra taps during translating/speaking are ignored.

## Known limitations (v1)

- Translation requires network (Claude API). Transcription can run on-device where Italian and English models are available.
- TTS uses Apple's built-in synthesizer. For higher-quality Italian voices, install enhanced voices via **iPhone Settings → Accessibility → Spoken Content → Voices**.
- `SFSpeechRecognizer` may finalize automatically during a long silence; the app treats that as end-of-turn.
- iOS Simulator audio routing is unreliable. Test on hardware.

## Stretch features (hooks in place, not built in v1)

- **Voice cloning** via ElevenLabs — swap `AppleTTSEngine` for `ElevenLabsTTSEngine` to have the Italian side sound like the user.
- **On-device translation fallback** using Apple's `Translation` framework (iOS 17.4+).
- **Live mode** — voice activity detection instead of tap-to-talk.
- **Additional language pairs** — add to `ConversationDirection` and the system prompts.

## Cost (at retail Anthropic pricing)

- Claude Sonnet 4.5 translation: roughly $0.003–$0.006 per turn.
- A 30-minute lively conversation: ≈ $0.30–$0.80.
- Apple speech recognition and text-to-speech: free.
