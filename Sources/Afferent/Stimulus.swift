import Foundation

/// A trigger event carrying raw or pre-interpreted payload toward a `Triggerable`.
///
/// `Stimulus` is intentionally minimal: it carries opaque bytes labelled with
/// a `mediaType`. Whether a given receiver can interpret those bytes is
/// decided by matching the `mediaType` against the receiver's
/// `acceptedMediaTypes` capability.
///
/// `Stimulus` does not encode priority, urgency, or routing intent. Those are
/// concerns of the cooperation layer that may follow trigger reception.
public struct Stimulus: Sendable, Hashable, Codable {

    public let id: UUID
    public let mediaType: String
    public let data: Data
    public let observedAt: Date
    public let metadata: [String: String]

    public init(
        id: UUID = UUID(),
        mediaType: String,
        data: Data,
        observedAt: Date = Date(),
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.mediaType = mediaType
        self.data = data
        self.observedAt = observedAt
        self.metadata = metadata
    }
}
