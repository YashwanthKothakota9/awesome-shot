import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.colorScheme) private var scheme
    @State private var accessGranted = false
    @State private var instantBanner = !ScreenshotPrefs.floatingThumbnailEnabled

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 84, height: 84)
                Text("Welcome to Awesome Shot")
                    .font(.system(size: 24, weight: .bold))
                Text("Take screenshots the way you always do. Awesome Shot pops out of the notch so you can name them and choose where they go.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 380)
            }

            HStack(spacing: 12) {
                shortcut("⌘⇧3", "Whole screen")
                shortcut("⌘⇧4", "Selection")
                shortcut("⌘⇧5", "All options")
            }

            VStack(spacing: 10) {
                step(done: accessGranted,
                     title: "Allow access to your screenshot folder",
                     detail: "macOS will ask once. Awesome Shot only reads new screenshots.",
                     button: accessGranted ? nil : "Allow") {
                    accessGranted = ScreenshotPrefs.requestFolderAccess()
                }
                step(done: instantBanner,
                     title: "Show the banner instantly",
                     detail: "Turns off macOS's floating thumbnail so you don't wait 5 seconds.",
                     button: instantBanner ? nil : "Turn on") {
                    ScreenshotPrefs.setFloatingThumbnail(enabled: false)
                    instantBanner = true
                }
                step(done: state.launchAtLogin,
                     title: "Open at login",
                     detail: "Keep Awesome Shot ready in your menu bar.",
                     button: state.launchAtLogin ? nil : "Turn on") {
                    state.setLaunchAtLogin(true)
                }
            }

            Button {
                state.hasCompletedOnboarding = true
                WindowManager.shared.closeOnboarding()
            } label: {
                Text("Get Started").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.42, green: 0.36, blue: 1.0))
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)

            Text("Awesome Shot lives in your menu bar  \(Image(systemName: "camera.aperture"))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(width: 520)
        .background(
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                LinearGradient(colors: [Color.purple.opacity(scheme == .dark ? 0.22 : 0.10), .clear, Color.blue.opacity(scheme == .dark ? 0.18 : 0.08)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            .ignoresSafeArea()
        )
        .onAppear {
            accessGranted = (try? FileManager.default.contentsOfDirectory(
                atPath: ScreenshotWatcher.currentScreenshotFolder().path)) != nil && state.hasCompletedOnboarding
        }
    }

    private func shortcut(_ keys: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(keys).font(.system(size: 18, weight: .semibold, design: .rounded))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(width: 110, height: 64)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.background.opacity(scheme == .dark ? 0.35 : 0.8)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(.primary.opacity(0.08)))
        .shadow(color: .black.opacity(scheme == .dark ? 0 : 0.06), radius: 6, y: 2)
    }

    private func step(done: Bool, title: String, detail: String, button: String?, action: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundStyle(done ? .green : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let button { Button(button, action: action) }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.background.opacity(scheme == .dark ? 0.3 : 0.75)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(.primary.opacity(0.07)))
    }
}
