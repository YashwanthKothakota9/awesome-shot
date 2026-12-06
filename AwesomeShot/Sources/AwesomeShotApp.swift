import SwiftUI

@main
struct AwesomeShotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state = AppState.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContentView()
                .environmentObject(state)
        } label: {
            Image(systemName: state.isPaused ? "camera.viewfinder" : "camera.aperture")
        }
        .menuBarExtraStyle(.menu)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var watcher: ScreenshotWatcher?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 1. Offer to move into /Applications when opened from the DMG or Downloads.
        if AppMover.moveToApplicationsIfNeeded() { return }

        // 2. Ask for permission to watch screenshots before doing anything else.
        DispatchQueue.main.async { self.ensurePermissionThenStart() }
    }

    private func ensurePermissionThenStart() {
        let state = AppState.shared
        if state.permissionGranted && Permission.hasFolderAccess {
            start(firstRun: false)
            return
        }
        switch Permission.ask() {
        case .granted:
            state.permissionGranted = true
            start(firstRun: !state.hasCompletedOnboarding)
        case .declined, .blockedByMacOS:
            NSApp.terminate(nil)
        }
    }

    private func start(firstRun: Bool) {
        let state = AppState.shared
        let watcher = ScreenshotWatcher { url, frontApp in
            BannerController.shared.enqueue(url: url, frontAppName: frontApp)
        }
        watcher.isPaused = { state.isPaused }
        watcher.start()
        self.watcher = watcher
        BannerController.shared.prewarm()

        // macOS only writes the screenshot file after its floating thumbnail disappears (~5 s).
        // Awesome Shot shows its own thumbnail, so turn Apple's off for an instant banner.
        if !state.didConfigureInstantBanner {
            state.didConfigureInstantBanner = true
            if ScreenshotPrefs.floatingThumbnailEnabled { ScreenshotPrefs.setFloatingThumbnail(enabled: false) }
        }

        if firstRun {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                WindowManager.shared.showOnboarding()
            }
        }
    }
}
