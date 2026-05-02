import Foundation
import Afferent

/// Minimal `Triggerable` implementation used by conformance tests.
///
/// Records every accepted stimulus and rejects any whose `mediaType`
/// falls outside the declared capability. Demonstrates that any value
/// type can satisfy the contract using only the Afferent package.
actor FakeTriggerable: Triggerable {

    let _accepted: Set<String>
    private(set) var received: [Stimulus] = []

    init(accepted: Set<String>) {
        self._accepted = accepted
    }

    nonisolated var acceptedMediaTypes: Set<String> {
        get async { _accepted }
    }

    func trigger(_ stimulus: Stimulus) async throws {
        guard _accepted.contains(stimulus.mediaType) else {
            throw AfferentError.mediaTypeNotAccepted(stimulus.mediaType)
        }
        received.append(stimulus)
    }
}
