import SwiftUI

@main
struct AuralDictationApp: App {
    @StateObject private var viewModel = DictationViewModel()
    @StateObject private var windows = WindowCoordinator()

    var body: some Scene {
        MenuBarExtra("Aural", systemImage: "waveform.circle.fill") {
            MenuPanel(viewModel: viewModel, windows: windows)
        }

        Window("Overlay", id: WindowID.overlay.rawValue) {
            OverlayView(viewModel: viewModel)
                .background(WindowAccessor(id: .overlay, windows: windows, configureOverlay: true))
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)

        Window("Debug", id: WindowID.debug.rawValue) {
            DebugView(viewModel: viewModel)
                .background(WindowAccessor(id: .debug, windows: windows, configureOverlay: false))
        }
        .windowResizability(.contentSize)
    }
}
