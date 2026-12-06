import SwiftUI
import ServiceManagement

struct RecentShot: Codable, Identifiable, Hashable {
    var id: String { path }
    let path: String
    let date: Date
    var url: URL { URL(fileURLWithPath: path) }
    var name: String { url.lastPathComponent }
}

enum DefaultFolderMode: String, CaseIterable, Identifiable {
    case screenshotFolder, lastUsed, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .screenshotFolder: return "Screenshot folder"
        case .lastUsed: return "Last folder I used"
        case .custom: return "A folder I choose"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    private let defaults = UserDefaults.standard

    @Published var isPaused: Bool { didSet { defaults.set(isPaused, forKey: "isPaused") } }
    @Published var autoCopy: Bool { didSet { defaults.set(autoCopy, forKey: "autoCopy") } }
    @Published var autoDismissSeconds: Int { didSet { defaults.set(autoDismissSeconds, forKey: "autoDismissSeconds") } }
    @Published var hasCompletedOnboarding: Bool { didSet { defaults.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") } }
    @Published var defaultFolderMode: DefaultFolderMode { didSet { defaults.set(defaultFolderMode.rawValue, forKey: "defaultFolderMode") } }
    @Published var customFolderPath: String? { didSet { defaults.set(customFolderPath, forKey: "customFolderPath") } }
    @Published var lastFolderPath: String? { didSet { defaults.set(lastFolderPath, forKey: "lastFolderPath") } }
    @Published var recentFolderPaths: [String] { didSet { defaults.set(recentFolderPaths, forKey: "recentFolderPaths") } }
    @Published var recents: [RecentShot] { didSet { saveRecents() } }
    var permissionGranted: Bool {
        get { defaults.bool(forKey: "permissionGranted") }
        set { defaults.set(newValue, forKey: "permissionGranted") }
    }
    var didConfigureInstantBanner: Bool {
        get { defaults.bool(forKey: "didConfigureInstantBanner") }
        set { defaults.set(newValue, forKey: "didConfigureInstantBanner") }
    }
    @Published var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled

    private init() {
        defaults.register(defaults: ["autoCopy": true, "autoDismissSeconds": 30])
        isPaused = defaults.bool(forKey: "isPaused")
        autoCopy = defaults.bool(forKey: "autoCopy")
        autoDismissSeconds = defaults.integer(forKey: "autoDismissSeconds")
        hasCompletedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
        defaultFolderMode = DefaultFolderMode(rawValue: defaults.string(forKey: "defaultFolderMode") ?? "") ?? .screenshotFolder
        customFolderPath = defaults.string(forKey: "customFolderPath")
        lastFolderPath = defaults.string(forKey: "lastFolderPath")
        recentFolderPaths = defaults.stringArray(forKey: "recentFolderPaths") ?? []
        if let data = defaults.data(forKey: "recents"),
           let items = try? JSONDecoder().decode([RecentShot].self, from: data) {
            recents = items
        } else {
            recents = []
        }
    }

    private func saveRecents() {
        if let data = try? JSONEncoder().encode(recents) { defaults.set(data, forKey: "recents") }
    }

    /// Folder the banner should pre-select for a screenshot that landed in `sourceFolder`.
    func preferredFolder(sourceFolder: URL) -> URL {
        switch defaultFolderMode {
        case .screenshotFolder:
            return sourceFolder
        case .lastUsed:
            if let p = lastFolderPath, FileManager.default.fileExists(atPath: p) { return URL(fileURLWithPath: p) }
            return sourceFolder
        case .custom:
            if let p = customFolderPath, FileManager.default.fileExists(atPath: p) { return URL(fileURLWithPath: p) }
            return sourceFolder
        }
    }

    func recordSave(file: URL, folder: URL) {
        lastFolderPath = folder.path
        var folders = recentFolderPaths.filter { $0 != folder.path }
        folders.insert(folder.path, at: 0)
        recentFolderPaths = Array(folders.prefix(5))

        var items = recents.filter { $0.path != file.path }
        items.insert(RecentShot(path: file.path, date: Date()), at: 0)
        recents = Array(items.prefix(10))
    }

    func pruneMissingRecents() {
        recents = recents.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Awesome Shot: launch at login change failed: \(error)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
