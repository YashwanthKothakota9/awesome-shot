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

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var watcher: ScreenshotWatcher?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let state = AppState.shared
        let watcher = ScreenshotWatcher { url, frontApp in
            BannerController.shared.enqueue(url: url, frontAppName: frontApp)
        }
        watcher.isPaused = { state.isPaused }
        watcher.start()
        BannerController.shared.prewarm()

        // macOS only writes the screenshot file after its floating thumbnail disappears (~5 s).
        // Awesome Shot shows its own thumbnail, so turn Apple's off for an instant banner.
        if !state.didConfigureInstantBanner {
            state.didConfigureInstantBanner = true
            if ScreenshotPrefs.floatingThumbnailEnabled { ScreenshotPrefs.setFloatingThumbnail(enabled: false) }
        }
        self.watcher = watcher

        if !state.hasCompletedOnboarding {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                WindowManager.shared.showOnboarding()
            }
        }
    }
}
