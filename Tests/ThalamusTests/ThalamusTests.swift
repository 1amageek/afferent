import Testing
import Foundation
import Afferent
@testable import Thalamus

@Suite("Thalamus relay")
struct ThalamusSuite {

    @Test("delivers each stimulus to every matching triggerable")
    func deliversToMatching() async throws {
        let source = ScriptedSource()
        let textOnly = RecordingTriggerable(accepted: ["text/plain"])
        let imageOnly = RecordingTriggerable(accepted: ["image/jpeg"])
        let multi = RecordingTriggerable(accepted: ["text/plain", "image/jpeg"])

        let thalamus = Thalamus(
            source: source,
            routes: [textOnly, imageOnly, multi]
        )

        let runTask = Task { try await thalamus.run() }

        await source.emit(Stimulus(mediaType: "text/plain", data: Data("a".utf8)))
        await source.emit(Stimulus(mediaType: "image/jpeg", data: Data([0xFF, 0xD8])))
        await source.finish()
        try await runTask.value

        let textCount = await textOnly.received.count
        let imageCount = await imageOnly.received.count
        let multiCount = await multi.received.count
        #expect(textCount == 1)
        #expect(imageCount == 1)
        #expect(multiCount == 2)
    }

    @Test("skips stimuli whose mediaType matches no route")
    func skipsUnmatched() async throws {
        let source = ScriptedSource()
        let textOnly = RecordingTriggerable(accepted: ["text/plain"])

        let thalamus = Thalamus(source: source, routes: [textOnly])
        let runTask = Task { try await thalamus.run() }

        await source.emit(Stimulus(mediaType: "application/x-unknown", data: Data()))
        await source.emit(Stimulus(mediaType: "text/plain", data: Data("hi".utf8)))
        await source.finish()
        try await runTask.value

        let received = await textOnly.received
        #expect(received.count == 1)
        #expect(received.first?.mediaType == "text/plain")
    }

    @Test("re-throws by default when a triggerable errors")
    func failFastDefault() async throws {
        struct Boom: Error, Equatable {}
        let source = ScriptedSource()
        let exploding = RecordingTriggerable(
            accepted: ["text/plain"],
            behavior: .throwOnTrigger(Boom())
        )

        let thalamus = Thalamus(source: source, routes: [exploding])
        let runTask = Task { try await thalamus.run() }

        await source.emit(Stimulus(mediaType: "text/plain", data: Data("a".utf8)))

        do {
            try await runTask.value
            Issue.record("run() must propagate the triggerable error")
        } catch is Boom {
            // expected
        } catch {
            Issue.record("unexpected error: \(error)")
        }

        await source.finish()
    }

    @Test("onError can observe an error and keep the loop running")
    func continueOnError() async throws {
        struct Boom: Error {}
        let source = ScriptedSource()
        let observed = ErrorObserver()
        let exploding = RecordingTriggerable(
            accepted: ["text/plain"],
            behavior: .throwOnTrigger(Boom())
        )
        let stable = RecordingTriggerable(accepted: ["text/plain"])

        let thalamus = Thalamus(
            source: source,
            routes: [exploding, stable],
            onError: { error, _, _ in
                await observed.record(error)
                return true
            }
        )

        let runTask = Task { try await thalamus.run() }
        await source.emit(Stimulus(mediaType: "text/plain", data: Data("a".utf8)))
        await source.emit(Stimulus(mediaType: "text/plain", data: Data("b".utf8)))
        await source.finish()
        try await runTask.value

        let stableCount = await stable.received.count
        let errorCount = await observed.count
        #expect(stableCount == 2)
        #expect(errorCount == 2)
    }

    @Test("onError can abort the loop by returning false")
    func onErrorAbort() async throws {
        struct Boom: Error {}
        let source = ScriptedSource()
        let exploding = RecordingTriggerable(
            accepted: ["text/plain"],
            behavior: .throwOnTrigger(Boom())
        )

        let thalamus = Thalamus(
            source: source,
            routes: [exploding],
            onError: { _, _, _ in false }
        )
        let runTask = Task { try await thalamus.run() }
        await source.emit(Stimulus(mediaType: "text/plain", data: Data()))

        do {
            try await runTask.value
            Issue.record("run() must abort and re-throw")
        } catch is Boom {
            // expected
        } catch {
            Issue.record("unexpected error: \(error)")
        }
        await source.finish()
    }

    @Test("shutdown ends the run loop and finishes the source")
    func shutdownEndsLoop() async throws {
        let source = ScriptedSource()
        let target = RecordingTriggerable(accepted: ["text/plain"])
        let thalamus = Thalamus(source: source, routes: [target])

        let runTask = Task { try await thalamus.run() }
        try await Task.sleep(nanoseconds: 20_000_000)
        await thalamus.shutdown()
        try await runTask.value

        let isFinished = await source.didFinish
        #expect(isFinished)
    }
}

// MARK: - Test doubles

/// `StimulusSource` that the test drives explicitly via `emit` / `finish`.
actor ScriptedSource: StimulusSource {

    private var continuation: AsyncThrowingStream<Stimulus, Error>.Continuation?
    private var isFinished: Bool = false

    nonisolated var emittedMediaTypes: Set<String> {
        get async { [] }
    }

    nonisolated func stimuli() -> AsyncThrowingStream<Stimulus, Error> {
        AsyncThrowingStream { continuation in
            Task { await self.attach(continuation) }
        }
    }

    func shutdown() async {
        await finish()
    }

    func emit(_ stimulus: Stimulus) async {
        // Wait for the continuation to be installed.
        var attempts = 0
        while continuation == nil, attempts < 100 {
            try? await Task.sleep(nanoseconds: 1_000_000)
            attempts += 1
        }
        continuation?.yield(stimulus)
    }

    func finish() async {
        guard !isFinished else { return }
        isFinished = true
        continuation?.finish()
        continuation = nil
    }

    var didFinish: Bool { isFinished }

    private func attach(_ c: AsyncThrowingStream<Stimulus, Error>.Continuation) {
        self.continuation = c
    }
}

/// `Triggerable` that records every stimulus and can be configured to
/// throw a particular error on the next call.
actor RecordingTriggerable: Triggerable {

    enum Behavior {
        case record
        case throwOnTrigger(any Error)
    }

    private let _accepted: Set<String>
    private let behavior: Behavior
    private(set) var received: [Stimulus] = []

    init(accepted: Set<String>, behavior: Behavior = .record) {
        self._accepted = accepted
        self.behavior = behavior
    }

    nonisolated var acceptedMediaTypes: Set<String> {
        get async { _accepted }
    }

    func trigger(_ stimulus: Stimulus) async throws {
        guard _accepted.contains(stimulus.mediaType) else {
            throw AfferentError.mediaTypeNotAccepted(stimulus.mediaType)
        }
        received.append(stimulus)
        if case .throwOnTrigger(let error) = behavior {
            throw error
        }
    }
}

actor ErrorObserver {
    private(set) var count: Int = 0
    func record(_: any Error) { count += 1 }
}
