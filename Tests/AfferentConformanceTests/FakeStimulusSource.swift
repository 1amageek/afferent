import Foundation
import Afferent

/// Minimal `StimulusSource` implementation used by conformance tests.
///
/// Holds a continuation, lets the test push values, and finishes the
/// stream on `shutdown()`. Demonstrates that the protocol can be
/// satisfied with a single AsyncThrowingStream.
actor FakeStimulusSource: StimulusSource {

    private let _emitted: Set<String>
    private var continuation: AsyncThrowingStream<Stimulus, Error>.Continuation?

    init(emitted: Set<String>) {
        self._emitted = emitted
    }

    nonisolated var emittedMediaTypes: Set<String> {
        get async { _emitted }
    }

    nonisolated func stimuli() -> AsyncThrowingStream<Stimulus, Error> {
        AsyncThrowingStream { continuation in
            Task { await self.attach(continuation: continuation) }
        }
    }

    func shutdown() async {
        continuation?.finish()
        continuation = nil
    }

    func emit(_ stimulus: Stimulus) {
        continuation?.yield(stimulus)
    }

    func fail(_ error: Error) {
        continuation?.finish(throwing: error)
        continuation = nil
    }

    private func attach(continuation: AsyncThrowingStream<Stimulus, Error>.Continuation) {
        self.continuation = continuation
    }
}
