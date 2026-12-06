import AppKit

/// Watches the macOS screenshot folder for new captures made with ⌘⇧3 / ⌘⇧4 / ⌘⇧5.
/// macOS tags every capture with the `kMDItemIsScreenCapture` extended attribute,
/// so we only react to real screenshots, not any image dropped into the folder.
final class ScreenshotWatcher {
    typealias Handler = (_ url: URL, _ frontAppName: String?) -> Void

    var isPaused: () -> Bool = { false }

    private let handler: Handler
    private var source: DispatchSourceFileSystemObject?
    private var folderFD: Int32 = -1
    private(set) var folder: URL = ScreenshotWatcher.currentScreenshotFolder()
    private var seen = Set<String>()
    private let startDate = Date()
    private var locationTimer: Timer?
    private var pendingScan: DispatchWorkItem?

    static let mediaExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "tif", "gif", "pdf", "bmp", "mov", "mp4"]

    init(handler: @escaping Handler) {
        self.handler = handler
    }

    /// Reads the folder chosen in the Screenshot app (⌘⇧5 › Options), falling back to the Desktop.
    static func currentScreenshotFolder() -> URL {
        let fm = FileManager.default
        if let raw = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"), !raw.isEmpty {
            let path = (raw as NSString).expandingTildeInPath
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
        }
        return fm.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Desktop")
    }

    func start() {
        // Remember what is already there so we never pop a banner for old files.
        for url in listMedia(in: folder) { seen.insert(url.path) }
        watch(folder)
        // The user can change the save location at any time from ⌘⇧5 › Options.
        locationTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.checkLocationChange()
        }
    }

    private func checkLocationChange() {
        let newFolder = Self.currentScreenshotFolder()
        guard newFolder.standardizedFileURL != folder.standardizedFileURL else { return }
        folder = newFolder
        for url in listMedia(in: folder) { seen.insert(url.path) }
        watch(folder)
    }

    private func watch(_ url: URL) {
        source?.cancel()
        source = nil
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else {
            NSLog("Awesome Shot: cannot watch \(url.path) (errno \(errno))")
            return
        }
        folderFD = fd
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .link], queue: .main)
        src.setEventHandler { [weak self] in self?.scheduleScan() }
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
    }

    private func scheduleScan() {
        pendingScan?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.scan() }
        pendingScan = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func scan() {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let frontName: String? = {
            guard let app = frontApp, app.bundleIdentifier != Bundle.main.bundleIdentifier else { return nil }
            let id = app.bundleIdentifier ?? ""
            if id.hasPrefix("com.apple.screencapture") { return nil }
            return app.localizedName
        }()

        let new = listMedia(in: folder)
            .filter { !seen.contains($0.path) }
            .sorted { (creationDate($0) ?? .distantPast) < (creationDate($1) ?? .distantPast) }

        for url in new {
            seen.insert(url.path)
            guard !Self.handledPaths.contains(url.path) else { continue }
            guard !isPaused() else { continue }
            guard Self.isScreenCapture(url) else { continue }
            if let created = creationDate(url), created < startDate { continue }
            handler(url, frontName)
        }
    }

    private func listMedia(in folder: URL) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles])) ?? []
        return items.filter { Self.mediaExtensions.contains($0.pathExtension.lowercased()) }
    }

    private func creationDate(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.creationDateKey]).creationDate
    }

    static func isScreenCapture(_ url: URL) -> Bool {
        let size = getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0)
        return size > 0
    }

    /// Files Awesome Shot itself created by renaming/moving, so they never trigger a second banner.
    static var handledPaths = Set<String>()
}
