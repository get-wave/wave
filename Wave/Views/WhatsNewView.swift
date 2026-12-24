import SwiftUI
import Combine

/// Shown once after an update, and any time from About. For the next release, replace the
/// highlights and set `version`.
struct WhatsNewView: View {
    static let version = "0.6.0"

    @Environment(AppState.self) private var appState
    @State private var micGranted = PermissionService.isMicrophoneAuthorized()
    @State private var accessibilityGranted = PermissionService.isAccessibilityGranted()

    var body: some View {
        @Bindable var state = appState

        VStack(alignment: .leading, spacing: WaveSpacing.section) {
            Text("What's new in Wave 0.6")
                .font(WaveFont.sheetTitle)

            if !micGranted || !accessibilityGranted {
                WaveSection("Allow access again") {
                    Text("This version has a new app ID, so macOS needs your permission once more. Dictation won't work until then.")
                        .font(WaveFont.detail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    PermissionRows(micGranted: micGranted, accessibilityGranted: accessibilityGranted)
                }
            }

            VStack(alignment: .leading, spacing: WaveSpacing.item) {
                highlight("bolt", "Parakeet speech", "Faster, and runs entirely on your Mac. Get it in Models.")
                highlight("powerplug", "Any AI provider", "Groq, OpenAI, OpenRouter, Ollama, LM Studio and more.")
                highlight("wand.and.stars", "Cleaner text", "Ums are removed as you dictate. Select text and press \u{2325}1 to polish.")
                highlight("macwindow", "Tuned for each app", "Set a style per app, with a Coding Agent for Cursor.")
                highlight("character.book.closed", "Learns your words", "Fix a misheard name once and Wave remembers it.")
                highlight("lock.shield", "Offline mode", "One switch in General blocks every cloud provider.")
            }

            Toggle("Share anonymous daily usage: words and features, never your text", isOn: $state.shareUsage)
                .toggleStyle(.checkbox)
                .font(WaveFont.caption)
                .foregroundStyle(.secondary)

            HStack {
                Link("Release notes", destination: URL(string: "https://github.com/get-wave/wave/releases")!)
                    .buttonStyle(.waveSubtle)
                Spacer()
                Button("Done") { appState.showWhatsNew = false }
                    .buttonStyle(.wavePrimary)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(WaveSpacing.sheet)
        .frame(width: 420)
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            micGranted = PermissionService.isMicrophoneAuthorized()
            accessibilityGranted = PermissionService.isAccessibilityGranted()
        }
    }

    private func highlight(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Color.brand)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(WaveFont.bodyEmphasis)
                Text(detail)
                    .font(WaveFont.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
