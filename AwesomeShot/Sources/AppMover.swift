import AppKit

/// Offers to move the app into /Applications when it is opened from the DMG or Downloads,
/// then relaunches the installed copy.
@MainActor
enum AppMover {
    /// Returns true when the app is relaunching from /Applications (the caller should stop).
    static func moveToApplicationsIfNeeded() -> Bool {
        #if DEBUG
        return false
        #else
        let source = Bundle.main.bundleURL
        let path = source.path
        if path.hasPrefix("/Applications/") || path.hasPrefix(NSHomeDirectory() + "/Applications/") { return false }
        if UserDefaults.standard.bool(forKey: "neverAskToMove") { return false }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.icon = NSApp.applicationIconImage
        alert.messageText = "Move Awesome Shot to your Applications folder?"
        alert.informativeText = "Awesome Shot works best from Applications, so it can keep running in the menu bar and open at login."
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Not Now")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"
        let response = alert.runModal()
        if alert.suppressionButton?.state == .on { UserDefaults.standard.set(true, forKey: "neverAskToMove") }
        guard response == .alertFirstButtonReturn else { return false }

        let dest = URL(fileURLWithPath: "/Applications").appendingPathComponent(source.lastPathComponent)
        let fm = FileManager.default
        do {
            if fm.fileExists(atPath: dest.path) {
                try fm.trashItem(at: dest, resultingItemURL: nil)
            }
            try fm.copyItem(at: source, to: dest)
        } catch {
            let fail = NSAlert()
            fail.messageText = "Couldn't move Awesome Shot"
            fail.informativeText = "Please drag it into Applications yourself.\n\n\(error.localizedDescription)"
            fail.runModal()
            return false
        }

        // Remove the downloaded copy (not when running from the read-only DMG).
        if !path.hasPrefix("/Volumes/") && !path.contains("/AppTranslocation/") {
            try? fm.trashItem(at: source, resultingItemURL: nil)
        }

        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: dest, configuration: config) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
        return true
        #endif
    }
}
