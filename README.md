# Afferent

A minimum contract for triggering an interpreter (typically a language
model) with typed input.

Afferent is the **afferent (incoming) signal layer**: it carries a
payload toward a downstream interpreter and lets that interpreter
declare which representations it can read. It does not coordinate,
prioritise, or route.

The shape of the package follows the biology of afferent neurons —
the peripheral nerves that carry signals **toward** the central
nervous system. See [PHILOSOPHY.md](PHILOSOPHY.md) for the full
rationale.

## Position

```
┌────────────────────────────────────────────────────────┐
│  External world                                        │
│  sensors, mailboxes, network, synthetic sources        │
└──────────────────────────┬─────────────────────────────┘
                           │  emits
┌──────────────────────────▼─────────────────────────────┐
│  StimulusSource                                        │
│  declares emittedMediaTypes · streams Stimulus         │
└──────────────────────────┬─────────────────────────────┘
                           │  Stimulus
┌──────────────────────────▼─────────────────────────────┐
│  Afferent contract                                     │
│  Stimulus value · capability declarations              │
└──────────────────────────┬─────────────────────────────┘
                           │  trigger(_:)
┌──────────────────────────▼─────────────────────────────┐
│  Triggerable                                           │
│  declares acceptedMediaTypes · interprets the payload  │
│  (LLM, rule engine, reflex layer, …)                   │
└────────────────────────────────────────────────────────┘
```

## Surface

- `Stimulus` — `(id, mediaType, data, observedAt, metadata)`
- `StimulusSource` — `emittedMediaTypes` capability + `stimuli()` stream + `shutdown()`
- `Triggerable` — `acceptedMediaTypes` capability + `trigger(_:)`
- `AfferentError.mediaTypeNotAccepted(String)`

That is the entire public API.

`StimulusSource` is the emitter-side contract; `Triggerable` is the
receiver-side contract. A consumer composes one or more sources into a
single stream and routes each stimulus to a `Triggerable` whose
`acceptedMediaTypes` covers the stimulus's `mediaType`.

## Install

Add the package to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/1amageek/afferent.git", from: "0.1.0")
],
targets: [
    .target(
        name: "YourTarget",
        dependencies: [
            .product(name: "Afferent", package: "afferent")
        ]
    )
]
```

## Quick example

A minimal `Triggerable` that accepts plain text and JPEG images:

```swift
import Foundation
import Afferent

actor MyInterpreter: Triggerable {

    nonisolated var acceptedMediaTypes: Set<String> {
        get async { ["text/plain", "image/jpeg"] }
    }

    func trigger(_ stimulus: Stimulus) async throws {
        let accepted = await acceptedMediaTypes
        guard accepted.contains(stimulus.mediaType) else {
            throw AfferentError.mediaTypeNotAccepted(stimulus.mediaType)
        }
        // Hand the stimulus to your model / rule engine here.
    }
}
```

A minimal `StimulusSource` that emits one synthetic stimulus and
finishes:

```swift
struct OneShotSource: StimulusSource {
    let payload: Data

    var emittedMediaTypes: Set<String> {
        get async { ["text/plain"] }
    }

    func stimuli() -> AsyncThrowingStream<Stimulus, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(
                Stimulus(mediaType: "text/plain", data: payload)
            )
            continuation.finish()
        }
    }

    func shutdown() async {}
}
```

Wiring them together is ordinary Swift — no part of the package
participates at runtime:

```swift
let source = OneShotSource(payload: Data("hello".utf8))
let target = MyInterpreter()
let accepted = await target.acceptedMediaTypes

for try await stimulus in source.stimuli() {
    if accepted.contains(stimulus.mediaType) {
        try await target.trigger(stimulus)
    }
}
```

## Design invariants

1. **No silent fallback.** A `mediaType` outside `acceptedMediaTypes`
   must raise `AfferentError.mediaTypeNotAccepted`.
2. **Open vocabulary.** `mediaType` is a free-form string.
   Domain-specific types such as `application/x-tactile-grid` are
   first-class.
3. **No state model.** Afferent does not represent wakefulness,
   queues, or schedules. State management belongs to the receiver.
4. **No coordination semantics.** Salience, intent, role, and
   evidence are not part of Afferent. They belong above this layer.

These are explained in [PHILOSOPHY.md](PHILOSOPHY.md).

## Composition

Multiple sources merge in the consumer; multiple receivers can be
fed from the same merged stream. The package itself stays out of
that wiring — it only declares the contracts at each end.

The natural upper neighbour is a cooperative coordination layer
(salience, role, evidence). Such a layer is intentionally separate
from Afferent and lives in its own package.

## Dependencies

Foundation only.

## Platforms

- iOS 17+
- macOS 14+
- watchOS 10+
- tvOS 17+
- visionOS 1+

## Status

`0.1.0` — initial public release. While the package is in `0.x` the
signatures may change. Stability promise begins at `1.0`; see
[PHILOSOPHY.md §9](PHILOSOPHY.md#9-stability-promise).

## License

MIT. See [LICENSE](LICENSE).
