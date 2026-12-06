import AppKit

/// The one permission Awesome Shot needs: reading the folder macOS saves screenshots to.
@MainActor
enum Permission {
    enum Outcome { case granted, declined, blockedByMacOS }

    static var hasFolderAccess: Bool {
        (try? FileManager.default.contentsOfDirectory(atPath: ScreenshotWatcher.currentScreenshotFolder().path)) != nil
    }

    private static var folderName: String { ScreenshotWatcher.currentScreenshotFolder().lastPathComponent }

    /// Shows our explanation first, then lets macOS show its own prompt.
    static func ask() -> Outcome {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.icon = NSApp.applicationIconImage
        alert.messageText = "Let Awesome Shot watch for your screenshots?"
        alert.informativeText = """
            Awesome Shot pops up from the notch whenever you press ⌘⇧3, ⌘⇧4 or ⌘⇧5, so you can name \
            and file the screenshot instantly.

            To do that it needs to see new screenshots in your “\(folderName)” folder. macOS will ask you \
            to confirm next. Nothing ever leaves your Mac.
            """
        alert.addButton(withTitle: "Allow")
        alert.addButton(withTitle: "Don't Allow")
        guard alert.runModal() == .alertFirstButtonReturn else {
            explainAndQuit()
            return .declined
        }

        // Touching the folder makes macOS show its "access files in your Desktop folder" prompt.
        if hasFolderAccess { return .granted }

        // The user (or a previous choice) denied it in macOS's own prompt.
        let blocked = NSAlert()
        blocked.icon = NSApp.applicationIconImage
        blocked.alertStyle = .warning
        blocked.messageText = "macOS blocked access to your “\(folderName)” folder"
        blocked.informativeText = """
            Awesome Shot can't see your screenshots without it. Turn on Awesome Shot under \
            System Settings › Privacy & Security › Files & Folders, then open the app again.
            """
        blocked.addButton(withTitle: "Open System Settings")
        blocked.addButton(withTitle: "Quit")
        if blocked.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") {
            NSWorkspace.shared.open(url)
        }
        return .blockedByMacOS
    }

    private static func explainAndQuit() {
        let alert = NSAlert()
        alert.icon = NSApp.applicationIconImage
        alert.alertStyle = .informational
        alert.messageText = "Awesome Shot needs this permission to work"
        alert.informativeText = "Without it, Awesome Shot can't see your screenshots, so it will quit now. Open it again any time to allow it."
        alert.addButton(withTitle: "Quit")
        alert.runModal()
    }
}
