import AppKit
import SwiftUI

/// Opens ordinary windows (Settings, Welcome) for a menu-bar-only app.
@MainActor
final class WindowManager {
    static let shared = WindowManager()
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?

    func showSettings() {
        if settingsWindow == nil {
            settingsWindow = makeWindow(title: "Awesome Shot Settings",
                                        view: SettingsView().environmentObject(AppState.shared))
        }
        present(settingsWindow!)
    }

    func showOnboarding() {
        if onboardingWindow == nil {
            onboardingWindow = makeWindow(title: "Welcome to Awesome Shot",
                                          view: OnboardingView().environmentObject(AppState.shared))
        }
        present(onboardingWindow!)
    }

    func closeOnboarding() { onboardingWindow?.close() }

    private func makeWindow<V: View>(title: String, view: V) -> NSWindow {
        let host = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: host)
        window.title = title
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    private func present(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}
