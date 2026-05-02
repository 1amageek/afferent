import Foundation

/// Anything that can be triggered by an afferent `Stimulus`.
///
/// A `Triggerable` declares the `mediaType` values it can interpret via
/// `acceptedMediaTypes`. Callers are responsible for matching a stimulus
/// against this capability before invoking `trigger(_:)`. Receivers that
/// receive an unsupported `mediaType` should throw
/// `AfferentError.mediaTypeNotAccepted`; silent acceptance is a contract
/// violation.
///
/// `Triggerable` does not model wakefulness, priority, or routing. It is
/// the smallest contract that lets a caller hand a typed payload to a
/// downstream interpreter (commonly an LLM) and learn whether the handoff
/// was accepted.
public protocol Triggerable: Sendable {

    /// The set of `mediaType` values this receiver can interpret.
    /// Treated as an open vocabulary — any IANA-style or domain-specific
    /// string is permitted.
    var acceptedMediaTypes: Set<String> { get async }

    /// Hand a stimulus to the receiver.
    ///
    /// Implementations must throw `AfferentError.mediaTypeNotAccepted` when
    /// the stimulus carries a `mediaType` outside `acceptedMediaTypes`.
    /// Other errors raised by the receiver propagate as-is.
    func trigger(_ stimulus: Stimulus) async throws
}
