import AppKit
import SwiftUI

struct OverlayView: View {
    @ObservedObject var viewModel: DictationViewModel

    var body: some View {
        VStack(spacing: 16) {
            Text("Aural")
                .font(.system(size: 22, weight: .semibold, design: .rounded))

            Text(viewModel.isRecording ? "Aufnahme läuft" : (viewModel.isProcessing ? "Verarbeite mit Apple LLM" : "Bereit"))
                .font(.subheadline)
                .foregroundStyle(viewModel.isRecording ? .red : .secondary)

            Button {
                viewModel.toggleRecording()
            } label: {
                Text(buttonLabel)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(viewModel.isRecording ? .red : .blue)
            .disabled(viewModel.isProcessing)

            Text(viewModel.statusMessage)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(20)
        .frame(width: 360)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(nsColor: .windowBackgroundColor).opacity(0.95))
        )
    }

    private var buttonLabel: String {
        if viewModel.isProcessing { return "Verarbeite..." }
        return viewModel.isRecording ? "Aufnahme stoppen" : "Aufnahme starten"
    }
}

struct DebugView: View {
    @ObservedObject var viewModel: DictationViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Debug Fenster")
                .font(.title3.bold())

            Text("Prompt")
                .font(.headline)
            TextEditor(text: $viewModel.systemPrompt)
                .font(.system(.body, design: .monospaced))
                .frame(width: 580, height: 150)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.gray.opacity(0.25)))

            HStack {
                Button("Prompt zurücksetzen") {
                    viewModel.resetPrompt()
                }
                .buttonStyle(.bordered)
                Spacer()
            }

            Text("Input (STT)")
                .font(.headline)
            TextEditor(text: $viewModel.rawTranscript)
                .frame(width: 580, height: 160)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.gray.opacity(0.25)))

            Text("Output (LLM)")
                .font(.headline)
            TextEditor(text: $viewModel.cleanedText)
                .frame(width: 580, height: 180)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.gray.opacity(0.25)))

            Text("Status: \(viewModel.statusMessage)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(minWidth: 620, minHeight: 640)
    }
}

struct MenuPanel: View {
    @ObservedObject var viewModel: DictationViewModel
    @ObservedObject var windows: WindowCoordinator
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Overlay zeigen") {
                openWindow(id: WindowID.overlay.rawValue)
                windows.show(.overlay)
            }
            Button("Overlay ausblenden") {
                windows.hide(.overlay)
            }

            Divider()

            Button("Debug öffnen") {
                openWindow(id: WindowID.debug.rawValue)
                windows.show(.debug)
            }
            Button("Debug ausblenden") {
                windows.hide(.debug)
            }

            Divider()

            Text("Status: \(viewModel.statusMessage)")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button("Beenden") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onAppear {
            openWindow(id: WindowID.overlay.rawValue)
        }
    }
}
