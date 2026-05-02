import Foundation
import Afferent

/// A relay that pulls stimuli from a single `StimulusSource` and routes
/// each stimulus to every `Triggerable` whose `acceptedMediaTypes`
/// contains the stimulus's `mediaType`.
///
/// Anatomically, the thalamus is the brain's afferent relay: with the
/// exception of olfaction, every sensory modality passes through it
/// before reaching the cortex, and modality-specific nuclei
/// (e.g. the lateral geniculate nucleus for vision, the medial
/// geniculate nucleus for audition, the ventral posterior nucleus for
/// somatosensation) project to their corresponding cortical areas.
/// The thalamocortical projection is itself an afferent — signals
/// continue *toward* higher centres at every stage — so a modality
/// relay belongs to the afferent layer, not above it. `Thalamus`
/// plays the same role for `Stimulus`: it receives a typed signal
/// and delivers it to the receivers whose declared capability covers
/// the type.
///
/// `Thalamus` is **optional**. The Afferent contract itself does not
/// route. A consumer that prefers a different wiring (custom
/// dispatch, parallel fan-out, priority queues, …) is free to skip
/// `Thalamus` entirely and call `Triggerable.trigger(_:)` directly.
///
/// ## Behaviour
/// - `run()` blocks until the source's stream finishes or
///   `shutdown()` is called.
/// - For each stimulus, every triggerable in `routes` whose
///   `acceptedMediaTypes` contains the stimulus's `mediaType` is
///   invoked **in declaration order**. Non-matching triggerables are
///   skipped silently — no `mediaTypeNotAccepted` error is raised
///   because the relay never delivers an unaccepted type.
/// - Errors thrown by a triggerable are surfaced explicitly: by
///   default `run()` re-throws (fail-fast). Callers can pass an
///   `onError` handler to inspect the error, log it, and decide
///   whether to keep the loop running.
public actor Thalamus<Source: StimulusSource> {

    /// Inspects an error raised by a triggerable. Return `true` to
    /// keep the run loop going, `false` to abort.
    public typealias ErrorHandler = @Sendable (any Error, Stimulus, any Triggerable) async -> Bool

    private let source: Source
    private let routes: [any Triggerable]
    private let onError: ErrorHandler?

    private var isShutDown: Bool = false

    public init(
        source: Source,
        routes: [any Triggerable],
        onError: ErrorHandler? = nil
    ) {
        self.source = source
        self.routes = routes
        self.onError = onError
    }

    /// Run the relay loop until the source's stream ends or
    /// `shutdown()` is called.
    ///
    /// Calling `run()` after `shutdown()` returns immediately without
    /// doing any work.
    public func run() async throws {
        if isShutDown { return }
        for try await stimulus in source.stimuli() {
            if isShutDown { break }
            for route in routes {
                let accepted = await route.acceptedMediaTypes
                guard accepted.contains(stimulus.mediaType) else { continue }
                do {
                    try await route.trigger(stimulus)
                } catch {
                    if let onError {
                        let keepGoing = await onError(error, stimulus, route)
                        if !keepGoing { throw error }
                    } else {
                        throw error
                    }
                }
            }
        }
    }

    /// Stop the relay. Subsequent iterations of an in-flight `run()`
    /// loop terminate at the next stimulus boundary, and the source's
    /// own `shutdown()` is invoked so any underlying watcher releases
    /// resources.
    public func shutdown() async {
        guard !isShutDown else { return }
        isShutDown = true
        await source.shutdown()
    }
}
