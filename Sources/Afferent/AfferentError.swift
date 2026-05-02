import Foundation

/// Errors raised by Afferent contracts.
///
/// Afferent does not silently fall back when a stimulus cannot be delivered.
/// Receivers must surface incompatibility through these typed errors so that
/// callers can choose to convert, reroute, or discard the stimulus
/// explicitly.
public enum AfferentError: Sendable, Error, Hashable {

    /// The stimulus carries a `mediaType` that the receiver does not declare
    /// in `acceptedMediaTypes`.
    case mediaTypeNotAccepted(String)
}
