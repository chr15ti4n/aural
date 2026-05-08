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
    private var didPlaceOverlay = false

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
        window.styleMask.insert(.fullSizeContentView)
        window.level = .floating
        window.isMovableByWindowBackground = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.title = ""
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true

        if !didPlaceOverlay {
            placeOverlayTopRight(window)
            didPlaceOverlay = true
        }
    }

    private func placeOverlayTopRight(_ window: NSWindow) {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let margin: CGFloat = 20
        var frame = window.frame
        frame.origin.x = visible.maxX - frame.width - margin
        frame.origin.y = visible.maxY - frame.height - margin
        window.setFrame(frame, display: true)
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
