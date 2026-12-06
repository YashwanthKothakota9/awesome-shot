import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @State private var thumbnailOn = ScreenshotPrefs.floatingThumbnailEnabled

    var body: some View {
        Form {
            Section("Saving") {
                Picker("Save new screenshots to", selection: $state.defaultFolderMode) {
                    ForEach(DefaultFolderMode.allCases) { Text($0.title).tag($0) }
                }
                if state.defaultFolderMode == .custom {
                    HStack {
                        Text(state.customFolderPath.map { ($0 as NSString).abbreviatingWithTildeInPath } ?? "No folder chosen")
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("Choose…") { chooseCustomFolder() }
                    }
                }
                Toggle("Copy to clipboard as well", isOn: $state.autoCopy)
                Picker("Hide banner if I don't respond", selection: $state.autoDismissSeconds) {
                    Text("Never").tag(0)
                    Text("After 10 seconds").tag(10)
                    Text("After 20 seconds").tag(20)
                    Text("After 30 seconds").tag(30)
                    Text("After 60 seconds").tag(60)
                }
            }

            Section("macOS screenshots") {
                LabeledContent("Screenshot folder") {
                    Text((ScreenshotWatcher.currentScreenshotFolder().path as NSString).abbreviatingWithTildeInPath)
                        .foregroundStyle(.secondary)
                }
                Toggle(isOn: Binding(get: { !thumbnailOn }, set: { instant in
                    ScreenshotPrefs.setFloatingThumbnail(enabled: !instant)
                    thumbnailOn = !instant
                })) {
                    Text("Show banner instantly")
                    Text("Turns off macOS's floating thumbnail, which otherwise delays the banner by about 5 seconds.")
                }
                Text("Change the screenshot folder from ⌘⇧5 › Options › Save to.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Open Awesome Shot at login", isOn: Binding(
                    get: { state.launchAtLogin },
                    set: { state.setLaunchAtLogin($0) }))
                Toggle("Pause Awesome Shot", isOn: $state.isPaused)
            }

            Section {
                HStack {
                    Text("Awesome Shot \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    Spacer()
                    Link("GitHub", destination: URL(string: "https://github.com/YashwanthKothakota9/awesome-shot")!)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func chooseCustomFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use Folder"
        if panel.runModal() == .OK, let url = panel.url { state.customFolderPath = url.path }
    }
}
