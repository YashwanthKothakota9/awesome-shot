import Foundation

/// Small helpers around Apple's own screenshot preferences (com.apple.screencapture).
enum ScreenshotPrefs {
    /// macOS waits ~5 s (while the floating thumbnail is visible) before writing the file.
    /// Turning that thumbnail off makes the Awesome Shot banner appear instantly.
    static var floatingThumbnailEnabled: Bool {
        let d = UserDefaults(suiteName: "com.apple.screencapture")
        return d?.object(forKey: "show-thumbnail") as? Bool ?? true
    }

    static func setFloatingThumbnail(enabled: Bool) {
        run("/usr/bin/defaults", ["write", "com.apple.screencapture", "show-thumbnail", "-bool", enabled ? "true" : "false"])
        run("/usr/bin/killall", ["SystemUIServer"])
    }

    /// Touching the folder makes macOS show the "allow access to Desktop" prompt right away,
    /// instead of in the middle of the user's first screenshot.
    static func requestFolderAccess() -> Bool {
        let folder = ScreenshotWatcher.currentScreenshotFolder()
        return (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil
    }

    @discardableResult
    private static func run(_ path: String, _ args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        do { try p.run(); p.waitUntilExit(); return p.terminationStatus } catch { return -1 }
    }
}
