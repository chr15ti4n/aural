import AppKit
import SwiftUI

enum WindowID: String {
    case overlay
    case debug
}

@MainActor
final class WindowCoordinator: ObservableObject {
    private weak var overlayWindow: NSWindow?
    private weak var debugWindow: NSWindow?

    func register(window: NSWindow, id: WindowID, configureOverlay: Bool) {
        switch id {
        case .overlay:
            overlayWindow = window
            if configureOverlay {
                configureOverlayWindow(window)
            }
        case .debug:
            debugWindow = window
        }
    }

    func show(_ id: WindowID) {
        window(for: id)?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func hide(_ id: WindowID) {
        window(for: id)?.orderOut(nil)
    }

    private func window(for id: WindowID) -> NSWindow? {
        switch id {
        case .overlay: return overlayWindow
        case .debug: return debugWindow
        }
    }

    private func configureOverlayWindow(_ window: NSWindow) {
        window.level = .floating
        window.isMovableByWindowBackground = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
    }
}

struct WindowAccessor: NSViewRepresentable {
    let id: WindowID
    @ObservedObject var windows: WindowCoordinator
    let configureOverlay: Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                windows.register(window: window, id: id, configureOverlay: configureOverlay)
                if id == .debug {
                    window.orderOut(nil)
                }
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                windows.register(window: window, id: id, configureOverlay: configureOverlay)
            }
        }
    }
}
