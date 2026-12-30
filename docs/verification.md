# Verification

December 29, 2026, Apple Swift 6.4, Xcode 27.0, macOS 27.3 arm64.

- `swift build --jobs 2`: succeeded after correcting the SwiftPM tools
  version to 6.2 (required by the macOS 26 manifest constant).
- `swift test --jobs 2`: 6 Swift Testing cases passed.
- `BriefProbe`: actual availability returned "On-device model available";
  no inference on the availability-only run.
- `BriefProbe --generate`: initial inference returned a generated
  object that failed output bounds, surfaced as an explicit validation error.
  Added minimum/maximum array-count guides and more specific brevity
  instructions and reran the complete build/test suite.
- Second and final `BriefProbe --generate`: succeeded using the already
  available default on-device model, one synthetic design-review note.
  The output is preserved in [live-probe.txt](live-probe.txt).
  Manual comparison with the source note found the four source actions
  reflected in the response; this single example does not measure accuracy.

The probe never calls inference when availability is unavailable. The two
inference attempts were deliberately bounded to 60 seconds at the process
level; the application does **not** promise a timeout or preemptive model
cancellation. No system model settings, Apple Intelligence settings,
model downloads or network model providers were changed or requested.

## Automated tests (6/6)

- Unavailable model does not generate or silently substitute an example.
- Output validation trims values and rejects blank summary, no points or
  excessive points.
- Successful result displays model origin; provider failure becomes error.
- Request A is canceled, B starts and succeeds, then A completes late:
  B's result and selected note remain intact.
- Cancel leaves idle; a manually selected example remains intact despite
  a late failure.
- Invalid model output is never presented as success.

Controlled continuations, not sleeps, determine completion order. The test
provider is a fake and does not run a language model. Actual available-model
probe evidence is separate. Real system cancellation behavior is not measured;
the UUID check protects presentation state even when a provider ignores
cancellation.

No interactive UI launch or screenshot was performed to avoid interrupting
the user's desktop. The SwiftUI executable was built successfully, not
interactively verified. No signing, distribution, accessibility interaction
audit, older OS runtime or broad model-quality evaluations.
