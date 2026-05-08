import AppKit
import SwiftUI

struct OverlayView: View {
    @ObservedObject var viewModel: DictationViewModel

    var body: some View {
        Button {
            viewModel.toggleRecording()
        } label: {
            Image(systemName: "waveform")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 58, height: 58)
                .background(
                    Circle()
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    Circle()
                        .stroke(borderColor, lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.18), radius: 7, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isProcessing)
        .help(tooltipText)
        .padding(8)
    }

    private var iconColor: Color {
        if viewModel.isRecording { return .red }
        return .primary
    }

    private var borderColor: Color {
        if viewModel.isRecording { return .red.opacity(0.9) }
        return .secondary.opacity(0.45)
    }

    private var tooltipText: String {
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
