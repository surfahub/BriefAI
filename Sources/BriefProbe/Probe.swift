import Foundation
import Darwin
import BriefCore

@main
@MainActor
enum Probe {
    static func main() async {
        let provider = FoundationBriefProvider()
        let availability = provider.availability()
        print(availability.description)
        guard CommandLine.arguments.contains("--generate"), availability.isAvailable else {
            print("No inference performed.")
            return
        }
        do {
            let brief = try await provider.generate(.designReview)
            print("Origin: on-device model")
            print("Summary: \(brief.summary)")
            for point in brief.points { print("- \(point)") }
        } catch {
            print("Generation failed: \(error.localizedDescription)")
            exit(EXIT_FAILURE)
        }
    }
}
