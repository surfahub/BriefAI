# BriefAI

**A first on-device Foundation Models experiment.** Turn a short fictional
note into a typed one-sentence summary and a list of key points. Native
SwiftUI for macOS, with no external model service, API key, account, or
third-party dependency.

Two fixed fictional notes make the experiment reproducible and avoid
processing personal input. The app shows real system model availability and
a reason if unavailable. A prewritten example is a separate, explicitly
labeled user action; it is never presented as AI output.

## Run

Requires macOS 26 or later and Swift 6.2+ with the corresponding Apple SDK.
Model availability depends on the device and Apple Intelligence state.
The app does not enable Apple Intelligence or request model downloads.

```sh
swift build --jobs 2
swift test --jobs 2
swift run --skip-build BriefAI
```

Alternatively open Package.swift in Xcode and run the BriefAI executable.
The package is a native SwiftUI executable, not a signed app distribution.

A separate console probe lets you inspect availability without inference:

```sh
swift run --skip-build BriefProbe
# Opt in to one fixed fictional note, only if the model is already available:
swift run --skip-build BriefProbe --generate
```

## How it works

- `@Generable` schema creates a typed response. `@Guide` sets a bounded number
  of points and asks for concise text.
- Each generation uses a new `LanguageModelSession` with
  `SystemLanguageModel.default`, Apple's on-device model.
- A separate domain value validates summary/point lengths and count. Typed
  structure is not proof of factual correctness, so the source stays visible.
- Main-actor observable presentation state owns a task and request UUID.
  Cancel, switching notes, or replacing a request invalidates the active
  ID before cancellation. A late result cannot overwrite a newer result.
- The provider seam and controlled continuation tests exercise state without
  loading the live model. Prewritten examples are clearly marked.

## One-hour learning path

1. Compare the generated schema with the domain value (10 min).
2. Read the availability switch and live provider (10 min).
3. Run the probe on an already available model and compare its result with
   the fictional note (10 min).
4. Trace generation, cancellation and request identity in BriefModel (15 min).
5. Run and explain the controlled late-completion tests (15 min).

## Verified scope

Build and six Swift Testing cases passed on macOS 27.3 arm64, Apple Swift 6.4,
Xcode 27.0 SDK. Real availability was available. One initial live attempt
returned out-of-bounds structured content, correctly rejected by validation.
The guide was tightened to constrain array count and prompt brevity; the
next real on-device inference succeeded on the same synthetic note. See
[verification](docs/verification.md) and [actual synthetic result](docs/live-probe.txt).

UI executable compiled; interactive window launch, visual screenshots,
accessibility and real UI cancellation were not verified. No claim of
general model accuracy, performance, sandboxed distribution, or tested
older macOS execution.

Official references:
[SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel),
[LanguageModelSession](https://developer.apple.com/documentation/foundationmodels/languagemodelsession),
[Generable](https://developer.apple.com/documentation/foundationmodels/generable),
[GenerationGuide](https://developer.apple.com/documentation/foundationmodels/generationguide).

Vladislav Tugolukov — AI-assisted portfolio lab, locally verified on macOS.
