import SwiftUI

struct MenuContentView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Text(state.isPaused ? "Awesome Shot is paused" : "Watching for ⌘⇧3 / ⌘⇧4 / ⌘⇧5")

        Toggle("Pause", isOn: $state.isPaused)

        Divider()

        if state.recents.isEmpty {
            Text("No saved screenshots yet")
        } else {
            Section("Recent screenshots") {
                ForEach(state.recents.prefix(8)) { shot in
                    Menu(shot.name) {
                        Button("Open") { NSWorkspace.shared.open(shot.url) }
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([shot.url]) }
                        Button("Copy to Clipboard") { ScreenshotSaver.copyToClipboard(shot.url) }
                    }
                }
            }
            Button("Clear Recents") { state.recents = [] }
        }

        Divider()

        Button("Open Screenshot Folder") {
            NSWorkspace.shared.open(ScreenshotWatcher.currentScreenshotFolder())
        }
        Button("Settings…") { WindowManager.shared.showSettings() }
            .keyboardShortcut(",")
        Button("Welcome Guide") { WindowManager.shared.showOnboarding() }

        Divider()

        Button("Quit Awesome Shot") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
