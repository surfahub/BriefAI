import Foundation
import BriefCore
import Testing

@MainActor
final class ControlledProvider: BriefProvider {
    var status: ModelAvailability = .available
    private var requests: [Int: CheckedContinuation<Brief, any Error>] = [:]
    private var waiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
    private(set) var started = 0

    func availability() -> ModelAvailability { status }

    func generate(_ note: SampleNote) async throws -> Brief {
        try await withCheckedThrowingContinuation { continuation in
            started += 1
            requests[started] = continuation
            let ready = waiters.filter { $0.count <= started }
            waiters.removeAll { $0.count <= started }
            for waiter in ready { waiter.continuation.resume() }
        }
    }
    func waitForStart(_ count: Int) async {
        if started >= count { return }
        await withCheckedContinuation { continuation in
            waiters.append((count, continuation))
        }
    }
    func finish(_ id: Int, _ result: Result<Brief, any Error>) {
        requests.removeValue(forKey: id)?.resume(with: result)
    }
}

@Suite("Brief state")
@MainActor
struct BriefTests {
    @Test func unavailableModelDoesNotGenerateOrSilentlyFallback() {
        let provider = ControlledProvider()
        provider.status = .unavailable("Unavailable fixture")
        let model = BriefModel(provider: provider)
        #expect(model.generate() == nil)
        #expect(model.state == .error("Unavailable fixture"))
        #expect(provider.started == 0)
        model.showExample()
        #expect(model.state == .result(SampleNote.designReview.fixture, .fixture))
    }

    @Test func generatedOutputValidation() throws {
        let valid = try Brief(summary: "  Summary  ", points: [" Point "]).validated()
        #expect(valid == Brief(summary: "Summary", points: ["Point"]))
        #expect(throws: BriefError.invalidOutput) { try Brief(summary: " ", points: ["Valid"]).validated() }
        #expect(throws: BriefError.invalidOutput) { try Brief(summary: "Valid", points: []).validated() }
        #expect(throws: BriefError.invalidOutput) { try Brief(summary: "Valid", points: Array(repeating: "Point", count: 5)).validated() }
    }

    @Test func successAndExplicitError() async throws {
        let provider = ControlledProvider()
        let model = BriefModel(provider: provider)
        let task = try #require(model.generate())
        await provider.waitForStart(1)
        let brief = Brief(summary: "Summary", points: ["Important"])
        provider.finish(1, .success(brief))
        await task.value
        #expect(model.state == .result(brief, .model))
        let failed = try #require(model.generate())
        await provider.waitForStart(2)
        provider.finish(2, .failure(BriefError.generationFailed))
        await failed.value
        #expect(model.state == .error(BriefError.generationFailed.localizedDescription))
    }

    @Test func lateCancelledRequestCannotOverwriteNewResult() async throws {
        let provider = ControlledProvider()
        let model = BriefModel(provider: provider)
        let a = try #require(model.generate())
        await provider.waitForStart(1)
        model.select(.releasePrep)
        let b = try #require(model.generate())
        await provider.waitForStart(2)
        let latest = Brief(summary: "Latest", points: ["B"])
        provider.finish(2, .success(latest))
        await b.value
        provider.finish(1, .success(Brief(summary: "Stale", points: ["A"])))
        await a.value
        #expect(model.state == .result(latest, .model))
        #expect(model.note == .releasePrep)
    }

    @Test func cancellationDiscardsLateErrorAndFixtureRemains() async throws {
        let provider = ControlledProvider()
        let model = BriefModel(provider: provider)
        let a = try #require(model.generate())
        await provider.waitForStart(1)
        model.cancel()
        #expect(model.state == .idle)
        model.showExample()
        provider.finish(1, .failure(BriefError.generationFailed))
        await a.value
        #expect(model.state == .result(SampleNote.designReview.fixture, .fixture))
    }

    @Test func invalidModelOutputNeverDisplayedAsSuccess() async throws {
        let provider = ControlledProvider()
        let model = BriefModel(provider: provider)
        let request = try #require(model.generate())
        await provider.waitForStart(1)
        provider.finish(1, .success(Brief(summary: "", points: [])))
        await request.value
        #expect(model.state == .error(BriefError.invalidOutput.localizedDescription))
    }
}
