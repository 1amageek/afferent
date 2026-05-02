import Foundation

/// Anything that emits afferent `Stimulus` values.
///
/// `StimulusSource` is the symmetric counterpart of `Triggerable`:
/// `Triggerable` declares what a downstream receiver can interpret;
/// `StimulusSource` declares what an upstream emitter can produce. A
/// consumer composes one or more sources into a single stream and routes
/// each stimulus to a `Triggerable` whose `acceptedMediaTypes` covers the
/// stimulus's `mediaType`.
///
/// Sources are generally long-lived (a mailbox watcher, a camera capture
/// session, a webhook listener) but the protocol is agnostic about
/// lifetime: a one-shot replay of stored stimuli is also a valid source.
/// Implementations are free to choose any internal mechanism (FSEvents,
/// polling, hardware callback, network listener).
///
/// A source must finish its `stimuli()` stream when `shutdown()` is
/// called. Until then the stream remains open even when momentarily
/// idle — emptiness does not signal end-of-source.
public protocol StimulusSource: Sendable {

    /// The set of `mediaType` values this source may emit.
    ///
    /// Treated as an open vocabulary, mirroring `Triggerable.acceptedMediaTypes`.
    /// An empty set means the source cannot enumerate its outputs ahead of
    /// time (e.g. a passthrough listener) — consumers must inspect each
    /// `Stimulus.mediaType` at runtime.
    var emittedMediaTypes: Set<String> { get async }

    /// A stream of stimuli produced by this source.
    ///
    /// The stream finishes only when the source is shut down or
    /// encounters an unrecoverable error. Implementations must surface
    /// failures by throwing into the stream rather than silently closing
    /// it.
    func stimuli() -> AsyncThrowingStream<Stimulus, Error>

    /// Stop emitting and finish the active `stimuli()` stream.
    ///
    /// After `shutdown()` returns, no further values will be delivered
    /// and any in-flight `for await` loop will terminate. Calling
    /// `shutdown()` more than once is a no-op.
    func shutdown() async
}
