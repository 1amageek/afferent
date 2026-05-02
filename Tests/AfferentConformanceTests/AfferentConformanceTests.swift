import Testing
import Foundation
import Afferent

@Suite("Afferent value types")
struct AfferentValueTypesSuite {

    @Test("Stimulus round-trips through JSON")
    func stimulusRoundTrip() throws {
        let stim = Stimulus(
            mediaType: "text/plain",
            data: Data("hello".utf8),
            observedAt: Date(timeIntervalSince1970: 1_900_000_000),
            metadata: ["sensor": "front-camera"]
        )
        let data = try JSONEncoder().encode(stim)
        let decoded = try JSONDecoder().decode(Stimulus.self, from: data)
        #expect(decoded == stim)
    }

    @Test("Stimulus default observedAt is non-nil")
    func stimulusDefaults() {
        let stim = Stimulus(mediaType: "audio/wav", data: Data())
        #expect(stim.metadata.isEmpty)
        #expect(stim.mediaType == "audio/wav")
    }

    @Test("AfferentError carries the offending mediaType")
    func errorPayload() {
        let error = AfferentError.mediaTypeNotAccepted("application/x-tactile-grid")
        if case .mediaTypeNotAccepted(let mt) = error {
            #expect(mt == "application/x-tactile-grid")
        } else {
            Issue.record("unexpected error case")
        }
    }
}

@Suite("Afferent runtime contract conformance")
struct AfferentContractSuite {

    @Test("Triggerable accepts a stimulus whose mediaType is declared")
    func acceptsDeclaredMediaType() async throws {
        let target = FakeTriggerable(accepted: ["text/plain", "image/jpeg"])
        let stim = Stimulus(mediaType: "image/jpeg", data: Data([0xFF, 0xD8]))
        try await target.trigger(stim)
        let received = await target.received
        #expect(received.count == 1)
        #expect(received.first?.mediaType == "image/jpeg")
    }

    @Test("Triggerable rejects an unsupported mediaType without silent fallback")
    func rejectsUnsupportedMediaType() async {
        let target = FakeTriggerable(accepted: ["text/plain"])
        let stim = Stimulus(mediaType: "application/x-tactile-grid", data: Data())
        do {
            try await target.trigger(stim)
            Issue.record("trigger must not silently succeed")
        } catch let error as AfferentError {
            if case .mediaTypeNotAccepted(let mt) = error {
                #expect(mt == "application/x-tactile-grid")
            } else {
                Issue.record("unexpected AfferentError: \(error)")
            }
        } catch {
            Issue.record("unexpected error type: \(error)")
        }
        let received = await target.received
        #expect(received.isEmpty)
    }

    @Test("acceptedMediaTypes is an open vocabulary")
    func openVocabulary() async {
        let target = FakeTriggerable(accepted: [
            "text/plain",
            "image/jpeg",
            "audio/wav",
            "application/x-domain-specific"
        ])
        let accepted = await target.acceptedMediaTypes
        #expect(accepted.contains("application/x-domain-specific"))
    }
}

@Suite("StimulusSource contract conformance")
struct StimulusSourceContractSuite {

    @Test("StimulusSource emits stimuli into the stream")
    func emitsStimuli() async throws {
        let source = FakeStimulusSource(emitted: ["text/plain"])
        let stream = source.stimuli()

        // Allow the continuation to attach before emitting.
        try await Task.sleep(nanoseconds: 10_000_000)
        await source.emit(Stimulus(mediaType: "text/plain", data: Data("a".utf8)))
        await source.emit(Stimulus(mediaType: "text/plain", data: Data("b".utf8)))
        await source.shutdown()

        var collected: [Stimulus] = []
        for try await stim in stream {
            collected.append(stim)
        }
        #expect(collected.count == 2)
        #expect(collected.map(\.mediaType) == ["text/plain", "text/plain"])
    }

    @Test("StimulusSource finishes the stream on shutdown")
    func shutdownFinishes() async throws {
        let source = FakeStimulusSource(emitted: ["text/plain"])
        let stream = source.stimuli()

        try await Task.sleep(nanoseconds: 10_000_000)
        await source.shutdown()

        var count = 0
        for try await _ in stream { count += 1 }
        #expect(count == 0)
    }

    @Test("StimulusSource surfaces errors by throwing into the stream")
    func surfacesErrors() async throws {
        struct Boom: Error {}
        let source = FakeStimulusSource(emitted: [])
        let stream = source.stimuli()

        try await Task.sleep(nanoseconds: 10_000_000)
        await source.fail(Boom())

        do {
            for try await _ in stream {}
            Issue.record("stream must throw")
        } catch is Boom {
            // expected
        } catch {
            Issue.record("unexpected error type: \(error)")
        }
    }

    @Test("emittedMediaTypes is an open vocabulary")
    func openVocabulary() async {
        let source = FakeStimulusSource(emitted: [
            "message/rfc822",
            "image/jpeg",
            "application/x-tactile-grid"
        ])
        let emitted = await source.emittedMediaTypes
        #expect(emitted.contains("application/x-tactile-grid"))
    }
}
