import Foundation
import FoundationModels
import Observation

public struct Brief: Equatable, Sendable {
    public let summary: String
    public let points: [String]
    public init(summary: String, points: [String]) {
        self.summary = summary
        self.points = points
    }

    public func validated() throws -> Brief {
        let summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let points = points.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard (1...240).contains(summary.count), (1...4).contains(points.count),
              points.allSatisfy({ (1...140).contains($0.count) }) else {
            throw BriefError.invalidOutput
        }
        return Brief(summary: summary, points: points)
    }
}

public enum SampleNote: String, CaseIterable, Identifiable, Sendable {
    case designReview = "Design review"
    case releasePrep = "Release preparation"
    public var id: Self { self }

    public var text: String {
        switch self {
        case .designReview:
            "The design team reviewed a fictional weather app. They agreed to simplify the home screen, use larger type, and test the new layout with three volunteers. The prototype review is planned for Friday."
        case .releasePrep:
            "A fictional project team has finished its first build. Before release, the team needs to fix one layout issue, run regression tests, and update the release notes. The release is not yet approved."
        }
    }

    /// Prewritten example tied only to this fixed synthetic note. Never inferred.
    public var fixture: Brief {
        switch self {
        case .designReview:
            Brief(summary: "A fictional design team agreed on changes and scheduled a prototype review.",
                  points: ["Simplify the home screen.", "Use larger type.",
                           "Test with three volunteers.", "Review the prototype Friday."])
        case .releasePrep:
            Brief(summary: "A fictional project has a first build but is not approved for release.",
                  points: ["Fix one layout issue.", "Run regression tests.",
                           "Update release notes."])
        }
    }
}

public enum ModelAvailability: Equatable, Sendable {
    case available
    case unavailable(String)

    public var description: String {
        switch self {
        case .available: "On-device model available"
        case .unavailable(let reason): reason
        }
    }
    public var isAvailable: Bool { self == .available }
}

public enum BriefError: LocalizedError, Equatable, Sendable {
    case unavailable(String)
    case invalidOutput
    case generationFailed

    public var errorDescription: String? {
        switch self {
        case .unavailable(let reason): reason
        case .invalidOutput: "The model returned an empty or out-of-bounds brief. Try again."
        case .generationFailed: "Generation failed. Try again or view the labeled example."
        }
    }
}

@MainActor
public protocol BriefProvider {
    func availability() -> ModelAvailability
    func generate(_ note: SampleNote) async throws -> Brief
}

/// The guided-generation type is distinct from the UI/domain result.
@Generable
struct GeneratedBrief {
    @Guide(description: "A concise one-sentence summary, no more than 240 characters")
    var summary: String
    @Guide(description: "One to four short key points supported by the note; each no more than 140 characters", .minimumCount(1), .maximumCount(4))
    var points: [String]
}

@MainActor
public struct FoundationBriefProvider: BriefProvider {
    public init() {}
    public func availability() -> ModelAvailability {
        switch SystemLanguageModel.default.availability {
        case .available: .available
        case .unavailable(.deviceNotEligible): .unavailable("This device is not eligible for the system model.")
        case .unavailable(.appleIntelligenceNotEnabled): .unavailable("Apple Intelligence is not enabled.")
        case .unavailable(.modelNotReady): .unavailable("The on-device model is not ready.")
        case .unavailable: .unavailable("The system model is currently unavailable.")
        @unknown default: .unavailable("Unknown model availability.")
        }
    }

    public func generate(_ note: SampleNote) async throws -> Brief {
        let status = availability()
        guard status.isAvailable else { throw BriefError.unavailable(status.description) }
        try Task.checkCancellation()
        // A fresh session per request; no session reuse or cloud-model routing.
        let session = LanguageModelSession(model: .default, instructions:
            "Extract a one-sentence summary and at most four short bullet points from the supplied fictional note. Use only its facts; do not add assumptions. Keep the summary under 160 characters and each point under 100 characters.")
        do {
            let response = try await session.respond(
                to: "Summarize this fictional note:\n\(note.text)",
                generating: GeneratedBrief.self,
                options: GenerationOptions(temperature: 0.2)
            )
            try Task.checkCancellation()
            return try Brief(summary: response.content.summary, points: response.content.points).validated()
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as BriefError {
            throw error
        } catch {
            let current = availability()
            if !current.isAvailable { throw BriefError.unavailable(current.description) }
            throw BriefError.generationFailed
        }
    }
}

public enum ResultOrigin: String, Equatable, Sendable {
    case model = "On-device model"
    case fixture = "Prewritten example · not AI"
}

public enum BriefState: Equatable, Sendable {
    case idle
    case generating
    case result(Brief, ResultOrigin)
    case error(String)
}

@MainActor @Observable
public final class BriefModel {
    public private(set) var note: SampleNote = .designReview
    public private(set) var availability: ModelAvailability
    public private(set) var state: BriefState = .idle

    @ObservationIgnored private let provider: any BriefProvider
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var activeID: UUID?

    public init(provider: any BriefProvider = FoundationBriefProvider()) {
        self.provider = provider
        availability = provider.availability()
    }

    public func refreshAvailability() { availability = provider.availability() }

    public func select(_ note: SampleNote) {
        cancel()
        self.note = note
        state = .idle
        refreshAvailability()
    }

    /// Returns the task for deterministic tests; UI can ignore it.
    @discardableResult
    public func generate() -> Task<Void, Never>? {
        cancel()
        refreshAvailability()
        guard availability.isAvailable else {
            state = .error(availability.description)
            return nil
        }
        let id = UUID()
        let input = note
        let provider = self.provider
        activeID = id
        state = .generating
        let task = Task { [weak self] in
            do {
                let brief = try await provider.generate(input).validated()
                guard let self, self.activeID == id else { return }
                try Task.checkCancellation()
                self.activeID = nil
                self.task = nil
                self.state = .result(brief, .model)
            } catch {
                guard let self, self.activeID == id else { return }
                self.activeID = nil
                self.task = nil
                if error is CancellationError || Task.isCancelled { self.state = .idle }
                else {
                    self.refreshAvailability()
                    self.state = .error((error as? BriefError)?.localizedDescription
                                        ?? BriefError.generationFailed.localizedDescription)
                }
            }
        }
        self.task = task
        return task
    }

    public func showExample() {
        cancel()
        state = .result(note.fixture, .fixture)
    }

    public func cancel() {
        activeID = nil
        task?.cancel()
        task = nil
        if state == .generating { state = .idle }
    }
}
