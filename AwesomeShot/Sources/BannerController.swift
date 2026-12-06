import AppKit
import SwiftUI
import QuickLookThumbnailing

/// Borderless panel that can take keyboard focus (so the name field works) without a title bar.
final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

struct PendingShot {
    let url: URL
    let frontAppName: String?
}

enum BannerPhase { case hidden, header, full, result, preview }

struct BannerResult: Equatable {
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
}

@MainActor
final class BannerModel: ObservableObject {
    @Published var phase: BannerPhase = .hidden
    @Published var url: URL?
    @Published var thumbnail: NSImage?
    @Published var name = ""
    @Published var folder: URL = ScreenshotWatcher.currentScreenshotFolder()
    @Published var suggestions: [String] = []
    @Published var copyToClipboard = true
    @Published var queuedCount = 0
    @Published var progress: Double = 1   // auto-dismiss countdown, 1 → 0
    @Published var timerActive = false
    @Published var errorMessage: String?
    @Published var result: BannerResult?
    @Published var infoText = ""
    @Published var quickFolders: [URL] = []
    @Published var systemIsDark = true
    @Published var fullImage: NSImage?
    @Published var isNaming = false
    var nameEdited = false
    var notchWidth: CGFloat = 190
    var notchHeight: CGFloat = 32
    var hasNotch = true

    func userInteracted() { timerActive = false }
}

@MainActor
final class BannerController {
    static let shared = BannerController()

    let model = BannerModel()
    private var panel: NotchPanel?
    private var queue: [PendingShot] = []
    private var isShowing = false
    private var previousApp: NSRunningApplication?
    private var countdown: Timer?

    static let panelSize = NSSize(width: 560, height: 240)
    static let previewPanelSize = NSSize(width: 900, height: 640)
    static let expandedWidth: CGFloat = 480
    private var currentScreen: NSScreen?

    /// Builds the panel and its SwiftUI view ahead of time so the first banner animates without a hitch.
    func prewarm() {
        configureGeometry(for: targetScreen())
        let p = makePanelIfNeeded()
        p.contentView?.layoutSubtreeIfNeeded()
        p.displayIfNeeded()
    }

    func enqueue(url: URL, frontAppName: String?) {
        queue.append(PendingShot(url: url, frontAppName: frontAppName))
        model.queuedCount = max(0, queue.count - (isShowing ? 0 : 1))
        if !isShowing { showNext() }
    }

    // MARK: - Showing

    private func showNext() {
        guard !queue.isEmpty else {
            isShowing = false
            return
        }
        let shot = queue.removeFirst()
        guard FileManager.default.fileExists(atPath: shot.url.path) else { showNext(); return }
        isShowing = true
        let state = AppState.shared

        model.url = shot.url
        model.thumbnail = NSImage(contentsOf: shot.url)
        model.suggestions = ScreenshotSaver.suggestions(for: shot.url, frontAppName: shot.frontAppName)
        model.name = model.suggestions.first ?? shot.url.deletingPathExtension().lastPathComponent
        model.folder = state.preferredFolder(sourceFolder: shot.url.deletingLastPathComponent())
        model.copyToClipboard = state.autoCopy
        copiedChangeCount = nil
        if model.copyToClipboard { copyNow() }
        model.queuedCount = queue.count
        model.errorMessage = nil
        model.result = nil
        model.fullImage = nil
        model.systemIsDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        model.infoText = Self.info(for: shot.url)
        model.quickFolders = quickFolders(including: model.folder)
        loadThumbnail(for: shot.url)
        model.nameEdited = false
        model.isNaming = true
        let url = shot.url
        Task {
            let smart = await NameSuggester.suggest(for: url, frontAppName: shot.frontAppName)
            await MainActor.run {
                guard self.model.url == url else { return }
                self.model.isNaming = false
                guard !smart.isEmpty else { return }
                var merged = smart
                for s in self.model.suggestions where !merged.contains(s) { merged.append(s) }
                self.model.suggestions = merged
                if !self.model.nameEdited {
                    withAnimation(.easeOut(duration: 0.25)) { self.model.name = smart[0] }
                }
            }
        }

        if let front = NSWorkspace.shared.frontmostApplication, front != NSRunningApplication.current {
            previousApp = front
        }

        let screen = targetScreen()
        configureGeometry(for: screen)
        let panel = makePanelIfNeeded()
        currentScreen = screen
        setPanelSize(Self.panelSize)
        model.phase = .hidden
        panel.displayIfNeeded()
        panel.orderFrontRegardless()

        // Dynamic-Island style: stretch sideways out of the notch, then drop down.
        // The second spring retargets the first, so the motion is one continuous gesture.
        DispatchQueue.main.async {
            withAnimation(.spring(duration: 0.38, bounce: 0.3)) { self.model.phase = .header }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(.spring(duration: 0.5, bounce: 0.28)) { self.model.phase = .full }
        }
        // Take keyboard focus only once the motion is under way, so app activation doesn't stall it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKey()
        }
        startCountdown(seconds: state.autoDismissSeconds)
        if UserDefaults.standard.bool(forKey: "demoScript") { runDemoScript() }
    }

    /// "1254 × 412 · 240 KB"
    static func info(for url: URL) -> String {
        var parts: [String] = []
        if let rep = NSImageRep(contentsOf: url), rep.pixelsWide > 0 {
            parts.append("\(rep.pixelsWide) × \(rep.pixelsHigh)")
        }
        if let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
            parts.append(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
        }
        return parts.joined(separator: " · ")
    }

    /// Screenshot folder + recently used folders, for one-click destination chips.
    private func quickFolders(including current: URL) -> [URL] {
        var paths = [ScreenshotWatcher.currentScreenshotFolder().path, current.path]
        paths += AppState.shared.recentFolderPaths
        var unique: [String] = []
        for p in paths where !unique.contains(p) && FileManager.default.fileExists(atPath: p) { unique.append(p) }
        return unique.prefix(4).map { URL(fileURLWithPath: $0) }
    }

    /// Native dropdown under the mouse: quick folders, then "Choose Folder…".
    func showFolderMenu() {
        model.userInteracted()
        let menu = NSMenu()
        for folder in model.quickFolders {
            let item = NSMenuItem(title: folder.lastPathComponent, action: #selector(FolderMenuTarget.pick(_:)), keyEquivalent: "")
            item.target = FolderMenuTarget.shared
            item.representedObject = folder
            item.image = NSWorkspace.shared.icon(forFile: folder.path)
            item.image?.size = NSSize(width: 16, height: 16)
            item.state = folder.standardizedFileURL == model.folder.standardizedFileURL ? .on : .off
            item.toolTip = folder.path
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let choose = NSMenuItem(title: "Choose Folder…", action: #selector(FolderMenuTarget.choose(_:)), keyEquivalent: "")
        choose.target = FolderMenuTarget.shared
        menu.addItem(choose)
        FolderMenuTarget.shared.controller = self
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    func selectFolder(_ url: URL) {
        model.userInteracted()
        withAnimation(.spring(duration: 0.3, bounce: 0.3)) {
            model.folder = url
            if !model.quickFolders.contains(url) { model.quickFolders = quickFolders(including: url) }
        }
    }

    private func loadThumbnail(for url: URL) {
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 240, height: 160),
                                                   scale: NSScreen.main?.backingScaleFactor ?? 2,
                                                   representationTypes: .thumbnail)
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] rep, _ in
            guard let image = rep?.nsImage else { return }
            DispatchQueue.main.async {
                if self?.model.url == url { self?.model.thumbnail = image }
            }
        }
    }

    private func targetScreen() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func configureGeometry(for screen: NSScreen) {
        let top = screen.safeAreaInsets.top
        if top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            model.hasNotch = true
            model.notchHeight = top
            model.notchWidth = max(120, screen.frame.width - left.width - right.width)
        } else {
            model.hasNotch = false
            model.notchHeight = 0
            model.notchWidth = 200
        }
    }

    private func makePanelIfNeeded() -> NotchPanel {
        if let panel { return panel }
        let p = NotchPanel(contentRect: NSRect(origin: .zero, size: Self.panelSize),
                           styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.isMovable = false
        p.hidesOnDeactivate = false
        p.becomesKeyOnlyIfNeeded = false
        p.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: BannerView(controller: self).environmentObject(model))
        host.frame = NSRect(origin: .zero, size: Self.panelSize)
        host.autoresizingMask = [.width, .height]
        p.contentView = host
        panel = p
        return p
    }

    // MARK: - Countdown

    private func startCountdown(seconds: Int) {
        countdown?.invalidate()
        model.progress = 1
        guard seconds > 0 else { model.timerActive = false; return }
        model.timerActive = true
        let total = Double(seconds)
        let start = Date()
        countdown = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] t in
            Task { @MainActor in
                guard let self else { t.invalidate(); return }
                guard self.model.timerActive else { t.invalidate(); return }
                let left = max(0, 1 - Date().timeIntervalSince(start) / total)
                self.model.progress = left
                if left <= 0 { t.invalidate(); self.keepOriginal() }
            }
        }
    }

    // MARK: - Actions

    /// Pasteboard changeCount right after we copied the current screenshot, so turning copy off
    /// only clears the clipboard when it still holds our image.
    private var copiedChangeCount: Int?

    private func copyNow() {
        guard let url = model.url else { return }
        ScreenshotSaver.copyToClipboard(url)
        copiedChangeCount = NSPasteboard.general.changeCount
    }

    func toggleCopy() {
        model.copyToClipboard.toggle()
        if model.copyToClipboard {
            copyNow()
        } else if copiedChangeCount == NSPasteboard.general.changeCount {
            NSPasteboard.general.clearContents()
            copiedChangeCount = nil
        }
    }

    func save() {
        guard let url = model.url else { return }
        do {
            let dest = try ScreenshotSaver.save(url, as: model.name, to: model.folder)
            if model.copyToClipboard { ScreenshotSaver.copyToClipboard(dest) }
            AppState.shared.recordSave(file: dest, folder: model.folder)
            NSSound(named: "Pop")?.play()
            dismiss(with: BannerResult(title: "Saved", detail: model.copyToClipboard ? "\(model.folder.lastPathComponent) · Copied" : model.folder.lastPathComponent,
                                       symbol: "checkmark.circle.fill", tint: .green))
        } catch {
            model.userInteracted()
            model.errorMessage = "Couldn't save: \(error.localizedDescription)"
        }
    }

    func keepOriginal() {
        if model.phase == .preview { closePreview(); return }
        dismiss(with: BannerResult(title: "Kept", detail: model.copyToClipboard ? "Copied to clipboard" : "Left as is",
                                   symbol: "tray.and.arrow.down.fill", tint: .blue))
    }

    func trash() {
        if let url = model.url { ScreenshotSaver.moveToTrash(url) }
        dismiss(with: BannerResult(title: "Moved to Bin", detail: "", symbol: "trash.fill", tint: .red))
    }

    func chooseFolder() {
        model.userInteracted()
        let open = NSOpenPanel()
        open.canChooseDirectories = true
        open.canChooseFiles = false
        open.canCreateDirectories = true
        open.allowsMultipleSelection = false
        open.prompt = "Use Folder"
        open.message = "Choose where to save this screenshot"
        open.directoryURL = model.folder
        open.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        NSApp.activate(ignoringOtherApps: true)
        if open.runModal() == .OK, let url = open.url { selectFolder(url) }
        panel?.makeKey()
    }

    /// Scripted walkthrough used only to record the website demo (launch with `-demoScript YES`).
    private func runDemoScript() {
        let title = "Awesome Shot Landing Page"
        let start = 1.6
        DispatchQueue.main.asyncAfter(deadline: .now() + start) { self.model.userInteracted(); self.model.nameEdited = true; self.model.name = "" }
        for (i, _) in title.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + start + 0.15 + Double(i) * 0.055) {
                self.model.name = String(title.prefix(i + 1))
            }
        }
        let afterTyping = start + 0.3 + Double(title.count) * 0.055
        DispatchQueue.main.asyncAfter(deadline: .now() + afterTyping + 0.6) { self.togglePreview() }
        DispatchQueue.main.asyncAfter(deadline: .now() + afterTyping + 2.6) { self.togglePreview() }
        DispatchQueue.main.asyncAfter(deadline: .now() + afterTyping + 3.6) {
            self.model.copyToClipboard = false
            self.save()
        }
    }

    /// Keeps the panel pinned to the top centre of the current screen at the given size.
    private func setPanelSize(_ size: NSSize) {
        guard let panel, let screen = currentScreen ?? NSScreen.main else { return }
        let frame = NSRect(x: screen.frame.midX - size.width / 2,
                           y: screen.frame.maxY - size.height,
                           width: size.width, height: size.height)
        panel.setFrame(frame, display: true)
    }

    /// Clicking the thumbnail grows the island into a large preview, right in front of everything.
    func togglePreview() {
        model.userInteracted()
        if model.phase == .preview {
            closePreview()
        } else {
            if model.fullImage == nil, let url = model.url { model.fullImage = NSImage(contentsOf: url) }
            setPanelSize(Self.previewPanelSize)
            withAnimation(.spring(duration: 0.5, bounce: 0.22)) { model.phase = .preview }
        }
    }

    private func closePreview() {
        withAnimation(.spring(duration: 0.42, bounce: 0.18)) { model.phase = .full }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self, self.model.phase == .full else { return }
            self.setPanelSize(Self.panelSize)
        }
    }

    /// Collapses into a small "Saved ✓" pill beside the notch, then tucks back into the notch.
    private func dismiss(with result: BannerResult? = nil) {
        countdown?.invalidate()
        model.timerActive = false
        var hold = 0.0
        if let result {
            model.result = result
            withAnimation(.spring(duration: 0.45, bounce: 0.35)) { model.phase = .result }
            hold = 1.1
            // Hand focus back right away so the user can keep working while the pill shows.
            if queue.isEmpty { previousApp?.activate() }
        } else {
            withAnimation(.spring(duration: 0.3, bounce: 0)) { model.phase = .header }
            hold = 0.14
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + hold) { [weak self] in
            withAnimation(.spring(duration: 0.35, bounce: 0)) { self?.model.phase = .hidden }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + hold + 0.4) { [weak self] in
            guard let self else { return }
            self.panel?.orderOut(nil)
            self.setPanelSize(Self.panelSize)
            self.model.url = nil
            if self.queue.isEmpty {
                self.isShowing = false
                self.previousApp?.activate()
                self.previousApp = nil
            } else {
                self.showNext()
            }
        }
    }
}

/// Bridges NSMenu item actions back to the banner controller.
@MainActor
final class FolderMenuTarget: NSObject {
    static let shared = FolderMenuTarget()
    weak var controller: BannerController?
    @objc func pick(_ sender: NSMenuItem) {
        if let url = sender.representedObject as? URL { controller?.selectFolder(url) }
    }
    @objc func choose(_ sender: NSMenuItem) { controller?.chooseFolder() }
}
