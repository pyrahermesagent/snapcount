# SnapCount 📸🔢

Snap a photo — an on-device **Gemma 4 E2B** model tells you which items it sees and how many of each. No cloud, no API keys: the LLM runs entirely on your phone.

Built with Flutter, runs on **iOS and Android**.

## How it works

| Screen | What it does |
|---|---|
| **Welcome** | Checks whether the Gemma 4 E2B model (~2.4 GB) is already on the device. If not, a button downloads it from HuggingFace with a progress bar. Once installed, the **START** button appears. |
| **Camera** | Live camera preview with a shutter button. |
| **Results** | The photo is sent to Gemma 4 E2B (running locally via [flutter_gemma](https://pub.dev/packages/flutter_gemma) / LiteRT-LM), which returns a JSON list of items. Shown as a list with a quantity badge per item. |

The model is prompted to answer with strict JSON (`[{"name": "apple", "quantity": 3}]`); the app tolerates markdown fences and surrounding prose when parsing.

### Code map

```
lib/
├── main.dart                    # FlutterGemma.initialize + app root
├── gemma_service.dart           # model download, install check, photo analysis
└── screens/
    ├── welcome_screen.dart      # model check / download / START
    ├── camera_screen.dart       # camera preview + shutter
    └── results_screen.dart      # inference spinner + item list
```

The model used is [`litert-community/gemma-4-E2B-it-litert-lm`](https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm) (`gemma-4-E2B-it.litertlm`, ~2.4 GB, multimodal). The repo is **public — no HuggingFace token is required**.

## Requirements

- **Flutter** 3.44+ (`flutter --version`)
- **Physical device strongly recommended** — inference needs an **arm64** device with ~4 GB RAM:
  - Android: `arm64-v8a` only (the `.litertlm` FFI engine ships no other ABIs; the build is restricted via `abiFilters`). Android emulators only work on an arm64 host (e.g. Apple Silicon Mac).
  - iOS: iOS 16+, arm64. The Simulator runs CPU-only and needs an Apple Silicon Mac; camera doesn't work in the Simulator, so use a real iPhone.
- **iOS builds:** Xcode 15+, CocoaPods (`sudo gem install cocoapods`)
- ~3 GB free storage on the device for the model, plus Wi-Fi for the one-time download.

## Run it

```bash
git clone https://github.com/pyrahermesagent/snapcount.git
cd snapcount
flutter pub get

# list connected devices
flutter devices

# run on a connected Android phone / iPhone
flutter run -d <device-id>
```

### Android specifics

Nothing extra — `flutter run` works out of the box. The manifest already declares `INTERNET`, `CAMERA` and the OpenCL `uses-native-library` entries needed for GPU inference on Android 12+.

For a release APK:

```bash
flutter build apk --release       # arm64-v8a only, by design
```

### iOS specifics

1. Install pods once:
   ```bash
   cd ios && pod install && cd ..
   ```
2. Open `ios/Runner.xcworkspace` in Xcode and set your **development team** under *Signing & Capabilities* (a free personal team works for device debugging).
3. The project already ships:
   - `Podfile` with `platform :ios, '16.0'` and static linkage (required by flutter_gemma),
   - `Runner.entitlements` with the **increased memory limit** entitlements (needed to hold a 2.4 GB model in RAM),
   - `NSCameraUsageDescription` in `Info.plist`.
4. Run:
   ```bash
   flutter run -d <iphone-device-id>
   ```

> **Note:** the increased-memory entitlements require a provisioning profile that includes them. With a paid Apple developer account this is automatic; on a free team, if signing fails, remove `com.apple.developer.kernel.increased-memory-limit` / `...increased-debugging-memory-limit` from `ios/Runner/Runner.entitlements` and try again (E2B usually still fits on recent iPhones).

## Debugging

### General Flutter debugging

```bash
flutter run                # debug mode, hot reload with `r`, hot restart with `R`
flutter run --release      # much faster inference — use this to judge real speed
flutter logs               # logs of an already-running app
flutter analyze            # static analysis
flutter test               # widget tests
```

- **Flutter DevTools** (widget inspector, memory, CPU profiler): while `flutter run` is active, press `v` or open the DevTools URL printed in the console.
- **VS Code / Android Studio:** open the project, select a device, press F5 — breakpoints work in all `lib/` code.

### Seeing what the model actually says

`flutter_gemma` logs prompts and generated tokens **in debug builds only** when verbose logging is on. Add this to `main()` while debugging:

```dart
FlutterGemma.logLevel = GemmaLogLevel.verbose;
```

Also, when the model returns something the app can't parse as JSON, the Results screen shows the **raw model output** instead of a list — that alone answers most "why is the list empty?" questions.

### Platform logs

```bash
# Android — native + plugin logs
adb logcat | grep -iE "flutter|gemma|litert"

# iOS — device console
open Xcode → Window → Devices and Simulators → select device → Open Console
```

### Common issues

| Symptom | Cause / fix |
|---|---|
| Download fails immediately | No network, or HuggingFace unreachable. The plugin retries up to 10× with backoff; check connectivity and tap *Try again*. |
| Download stuck at some % after app was backgrounded | Keep the app foregrounded during the download (large downloads use a foreground service on Android, but iOS pauses background transfers). Restarting the download resumes cleanly. |
| App crashes when analysis starts (Android) | Device is not arm64-v8a, or out of memory. The `.litertlm` engine needs an arm64 device with ~4 GB RAM. |
| App is killed on iOS when the model loads | Memory limit. Make sure the entitlements are signed in (see iOS specifics above) and close other apps. Use a recent iPhone (12 or newer recommended). |
| First analysis takes a minute | Normal — the 2.4 GB model is loaded into RAM on first inference. Later photos are much faster. Keep the app open between shots. |
| Inference very slow | You're probably in debug mode — run `flutter run --release`. Also, the GPU backend is preferred, but some devices silently fall back to CPU. |
| Camera screen shows "permission denied" | Grant camera permission in system settings (iOS: Settings → SnapCount; Android: App info → Permissions). |
| `Podfile` errors on `pod install` | Run `flutter pub get` first (the Podfile reads `Generated.xcconfig`), then `cd ios && pod repo update && pod install`. |

## Changing the model

Everything model-related lives in `lib/gemma_service.dart`:

- `modelUrl` / `modelFilename` — swap in another multimodal `.litertlm` model (e.g. Gemma 4 E4B for better accuracy, if the device has the RAM).
- `_prompt` — tune what/how the model counts.
- If you switch to a **gated** HuggingFace model (e.g. `google/gemma-3n-…`), pass a token:
  ```bash
  flutter run --dart-define=HUGGINGFACE_TOKEN=hf_xxx
  ```
  `main.dart` already reads `HUGGINGFACE_TOKEN` from the environment. Never commit tokens.

## Privacy

Photos never leave the device. The only network traffic is the one-time model download from HuggingFace.
