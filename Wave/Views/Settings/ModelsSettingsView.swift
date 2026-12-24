import SwiftUI

struct ModelsSettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var showProviderPicker = false
    @State private var showLLMPicker = false
    @State private var openProvider: AIProvider?

    var body: some View {
        VStack(alignment: .leading, spacing: WaveSpacing.section) {
            WaveSection("Active Models") {
                modelRow(
                    icon: "waveform",
                    label: "Speech",
                    value: speechModelLabel,
                    needsSetup: needsSpeech,
                    action: { showProviderPicker = true }
                )
                modelRow(
                    icon: "brain",
                    label: "AI",
                    value: aiModelLabel,
                    needsSetup: !appState.isConnected(appState.llmProvider),
                    action: { showLLMPicker = true }
                )
            }

            WaveSection("Connections") {
                if appState.connections.isEmpty {
                    Text("Add a provider to use cloud speech, AI Mode and transforms.")
                        .font(WaveFont.detail)
                        .foregroundStyle(.secondary)
                }
                ForEach(appState.connections) { connectionRow($0) }
            } accessory: {
                Menu {
                    ForEach(AIProvider.allCases.filter { !appState.isConnected($0) }) { provider in
                        Button(provider.displayName) { openProvider = provider }
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .disabled(appState.connections.count == AIProvider.allCases.count)
                .help("Add a connection")
                .accessibilityLabel("Add a connection")
            }
        }
        .padding(WaveSpacing.page)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sheet(isPresented: $showProviderPicker) {
            ProviderPickerView()
                .environment(appState)
                .frame(width: 420)
        }
        .sheet(isPresented: $showLLMPicker) {
            LLMPickerView()
                .environment(appState)
                .frame(width: 520)
        }
        .sheet(item: $openProvider) { provider in
            ConnectionSheet(provider: provider)
                .environment(appState)
                .frame(width: 380)
        }
        .task {
            for provider in appState.connections where appState.providerStatus[provider] == nil {
                await appState.verifyProvider(provider)
            }
        }
    }

    // MARK: - Connections

    @ViewBuilder
    private func connectionRow(_ provider: AIProvider) -> some View {
        let uses = appState.uses(of: provider)

        HStack(spacing: 6) {
            Text(provider.displayName)
                .font(WaveFont.bodyEmphasis)
            statusBadge(provider)
            ForEach(uses, id: \.self) { WaveTag($0) }
            if case .error(let message) = appState.providerStatus[provider] {
                Text(message)
                    .font(WaveFont.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(message)
            } else if uses.isEmpty {
                Text("Not in use")
                    .font(WaveFont.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Button("Edit") { openProvider = provider }
                .buttonStyle(.wave)
        }
        .waveCard()
    }

    @ViewBuilder
    private func statusBadge(_ provider: AIProvider) -> some View {
        switch appState.providerStatus[provider] {
        case .checking:
            ProgressView().controlSize(.mini)
        case .operational:
            Circle().fill(Color.waveSuccess).frame(width: 6, height: 6)
        case .error:
            Circle().fill(Color.waveDanger).frame(width: 6, height: 6)
        case .unknown, nil:
            EmptyView()
        }
    }

    // MARK: - Active models

    private var speechModelLabel: String {
        if appState.transcriptionProvider == .fluidAudio {
            return appState.fluidAudioDownloadProgress != nil ? "Downloading\u{2026}"
                : appState.isFluidAudioLoading ? "Preparing\u{2026}" : appState.fluidAudioModel.name
        }
        if let cloud = appState.transcriptionProvider.cloudProvider {
            return appState.isConnected(cloud) ? "\(cloud.displayName) \u{00B7} \(appState.cloudTranscriptionModel)" : "\(cloud.displayName) isn't connected"
        }
        if let path = appState.modelManager.selectedModelPath {
            return "Local \u{00B7} \(URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent)"
        }
        return "No model selected"
    }

    private var needsSpeech: Bool {
        appState.transcriptionProvider.cloudProvider.map { !appState.isConnected($0) }
            ?? (appState.transcriptionProvider == .local && appState.modelManager.selectedModelPath == nil)
    }

    private var aiModelLabel: String {
        guard appState.isConnected(appState.llmProvider) else { return "Not set up" }
        let model = llmModels.first(where: { $0.id == appState.aiModel })?.name ?? appState.aiModel
        return "\(appState.llmProvider.displayName) \u{00B7} \(model.isEmpty ? "choose a model" : model)"
    }

    @ViewBuilder
    private func modelRow(icon: String, label: String, value: String, needsSetup: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: icon)
                .font(WaveFont.detail)
                .foregroundStyle(.secondary)
                .frame(width: 16)
            Text(label)
                .font(WaveFont.bodyEmphasis)
            Spacer()
            Text(value)
                .font(WaveFont.detail)
                .foregroundStyle(needsSetup ? Color.waveWarning : .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Button(needsSetup ? "Set Up" : "Change\u{2026}") { action() }
                .buttonStyle(needsSetup ? .wavePrimary : .wave)
        }
        .waveCard()
    }
}
