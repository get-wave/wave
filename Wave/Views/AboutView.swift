import SwiftUI

struct AboutView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        ScrollView {
            VStack(alignment: .leading, spacing: WaveSpacing.section) {
                WaveSection("Wave") {
                    Text("Wave is a macOS app that turns your voice into text, anywhere you type. Press a shortcut, speak, and your words appear at the cursor — no setup, no interruptions.")
                        .font(WaveFont.detail)
                        .foregroundStyle(.secondary)
                }

                WaveSection("About") {
                    if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                        helpRow("Version", value: version)
                    }
                    HStack {
                        Text("What's new")
                            .font(WaveFont.detail)
                        Spacer()
                        Button("Show") { appState.showWhatsNew = true }
                            .buttonStyle(.wave)
                    }
                    HStack {
                        Text("Source")
                            .font(WaveFont.detail)
                        Spacer()
                        Link("GitHub", destination: URL(string: "https://github.com/get-wave/wave")!)
                            .font(WaveFont.detail)
                    }
                    HStack {
                        Text("Community")
                            .font(WaveFont.detail)
                        Spacer()
                        Link("Discord", destination: URL(string: "https://discord.com/invite/3kUSy2d")!)
                            .font(WaveFont.detail)
                    }
                    HStack {
                        Text("Feedback")
                            .font(WaveFont.detail)
                        Spacer()
                        Link("GitHub Issues", destination: URL(string: "https://github.com/get-wave/wave/issues")!)
                            .font(WaveFont.detail)
                    }
                }

                WaveSection("Help improve Wave") {
                    Toggle("Share anonymous usage", isOn: $state.shareUsage)
                        .font(WaveFont.body)
                    Text("Sent once for each day you use Wave: its version, words spoken, features used, weeks since you started, and whether it's your first report that week. Never your text, your apps or an ID. Paused in offline mode.")
                        .font(WaveFont.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(WaveSpacing.page)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }


    private func helpRow(_ label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(WaveFont.detail)
            Spacer()
            Text(value)
                .font(WaveFont.detail)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
