import BriefCore
import SwiftUI

@main
struct BriefAIApp: App {
    var body: some Scene {
        WindowGroup("BriefAI") { BriefView() }
            .defaultSize(width: 960, height: 620)
            .windowResizability(.contentMinSize)
    }
}

struct BriefView: View {
    @State private var model = BriefModel()
    private let accent = Color(red: 0.25, green: 0.66, blue: 0.85)

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Label("BRIEFAI", systemImage: "text.bubble")
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(accent)
                    Text("From note to brief.")
                        .font(.system(size: 36, weight: .heavy, design: .serif))
                    Text("A local Foundation Models experiment with fictional examples.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Label(model.availability.description, systemImage: model.availability.isAvailable ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .foregroundStyle(model.availability.isAvailable ? .green : .orange)
                        .font(.subheadline.weight(.medium))
                    Button("Check availability", systemImage: "arrow.clockwise") { model.refreshAvailability() }
                        .buttonStyle(.borderless)
                }
            }
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("01 / SOURCE NOTE").font(.system(.caption, design: .monospaced, weight: .bold)).foregroundStyle(.secondary)
                    Picker("Fictional note", selection: Binding(get: { model.note }, set: model.select)) {
                        ForEach(SampleNote.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Text(model.note.text)
                        .font(.title3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 10)
                    HStack {
                        Button("Generate locally", systemImage: "sparkle") { model.generate() }
                            .buttonStyle(.borderedProminent)
                            .tint(accent)
                            .disabled(!model.availability.isAvailable || model.state == .generating)
                        if model.state == .generating {
                            Button("Cancel") { model.cancel() }
                        }
                    }
                    Button("View prewritten example") { model.showExample() }.buttonStyle(.link)
                    Text("Examples only. No personal input, API keys or remote service.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(22)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
                resultPanel
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(22)
                    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
            }
            Text("Generated summaries can be incomplete or inaccurate. Compare them with the source note.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(minWidth: 820, minHeight: 510)
        .onAppear { model.refreshAvailability() }
        .onDisappear { model.cancel() }
    }

    private var resultPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("02 / STRUCTURED BRIEF").font(.system(.caption, design: .monospaced, weight: .bold)).foregroundStyle(.secondary)
            switch model.state {
            case .idle:
                ContentUnavailableView("Ready when you are", systemImage: "list.bullet.rectangle", description: Text("Generate a brief if the model is available, or inspect the explicit example."))
            case .generating:
                VStack(alignment: .leading, spacing: 12) {
                    ProgressView().controlSize(.regular)
                    Text("Generating on device…").font(.headline)
                    Text("Cancel to discard this request.").foregroundStyle(.secondary)
                }
                .padding(.top, 30)
            case .result(let brief, let origin):
                ScrollView {
                    VStack(alignment: .leading, spacing: 17) {
                        Label(origin.rawValue, systemImage: origin == .model ? "sparkle" : "doc.text")
                            .font(.caption.weight(.semibold)).foregroundStyle(origin == .model ? accent : .orange)
                        Text("SUMMARY").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        Text(brief.summary).font(.title3.weight(.medium)).textSelection(.enabled)
                        Divider()
                        Text("KEY POINTS").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        ForEach(Array(brief.points.enumerated()), id: \.offset) { index, point in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1).").font(.system(.body, design: .monospaced)).foregroundStyle(accent)
                                Text(point).textSelection(.enabled)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .error(let message):
                ContentUnavailableView("Could not generate", systemImage: "exclamationmark.triangle", description: Text(message))
            }
        }
    }
}
