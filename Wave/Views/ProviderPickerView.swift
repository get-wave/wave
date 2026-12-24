import SwiftUI
import UniformTypeIdentifiers

struct ProviderPickerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    /// What the window shows. Nothing changes until the user presses Use.
    @State private var browsing: TranscriptionProvider?
    @State private var customModel = ""

    var body: some View {
        let shown = browsing ?? (appState.transcriptionProvider.isOnDevice ? .local : appState.transcriptionProvider)

        VStack(alignment: .leading, spacing: WaveSpacing.section) {
            HStack {
                Text("Speech Model")
                    .font(WaveFont.sheetTitle)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(WaveFont.dismissIcon)
                }
                .buttonStyle(.waveIcon)
            }

            Picker("", selection: Binding(get: { shown }, set: { browsing = $0 })) {
                Text("On this Mac").tag(TranscriptionProvider.local)
                Text("Groq").tag(TranscriptionProvider.groq)
                Text("OpenAI").tag(TranscriptionProvider.openai)
                Text("Custom").tag(TranscriptionProvider.custom)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if let cloud = shown.cloudProvider {
                cloudContent(cloud)
            } else {
                localContent
            }
        }
        .padding(WaveSpacing.sheet)
    }

    // MARK: - Local

    @ViewBuilder
    private var localContent: some View {
        WaveSection("Fastest") {
            ForEach(FluidAudioModel.allCases) { model in
                fluidAudioRow(model)
            }
        }

        WaveSection("Whisper \u{00B7} 99 languages") {
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(WhisperModel.available) { model in
                        modelRow(model)
                    }
                }
            }
            .frame(maxHeight: 200)
        }

        HStack {
            Text("Or locate a model file:")
                .font(WaveFont.body)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Choose File...") {
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.init(filenameExtension: "bin")!]
                panel.canChooseDirectories = false
                panel.allowsMultipleSelection = false
                if panel.runModal() == .OK, let url = panel.url {
                    appState.modelManager.selectModelAtPath(url.path)
                    useWhisper()
                }
            }
            .buttonStyle(.wave)
        }
    }

    // MARK: - Cloud

    @ViewBuilder
    private func cloudContent(_ provider: AIProvider) -> some View {
        if appState.isConnected(provider) {
            WaveSection("Model") {
                if provider == .custom {
                    HStack(spacing: 6) {
                        TextField("Model name", text: $customModel)
                            .textFieldStyle(.roundedBorder)
                            .font(WaveFont.mono)
                        if isActive(provider, customModel) {
                            activeLabel
                        } else {
                            Button("Use") { appState.useSpeech(provider, model: customModel) }
                                .buttonStyle(.wave)
                                .disabled(customModel.isEmpty)
                        }
                    }
                    .onAppear {
                        customModel = appState.transcriptionProvider == .custom ? appState.cloudTranscriptionModel : provider.transcriptionModels[0]
                    }
                } else {
                    ForEach(provider.transcriptionModels, id: \.self) { model in
                        HStack {
                            Text(model)
                                .font(WaveFont.bodyEmphasis)
                            Spacer()
                            if isActive(provider, model) {
                                activeLabel
                            } else {
                                Button("Use") { appState.useSpeech(provider, model: model) }
                                    .buttonStyle(.wave)
                            }
                        }
                        .waveCard(tint: isActive(provider, model) ? .brand : nil)
                    }
                }
                Text("When in use, your recordings are sent to \(provider == .custom ? "this address" : provider.displayName) to be transcribed.")
                    .font(WaveFont.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            WaveSection("Connect \(provider.displayName)") {
                ConnectionForm(provider: provider, actionTitle: "Connect & Use") {
                    appState.useSpeech(provider, model: provider.transcriptionModels[0])
                }
            }
        }
    }

    private func isActive(_ provider: AIProvider, _ model: String) -> Bool {
        appState.transcriptionProvider.cloudProvider == provider && appState.cloudTranscriptionModel == model
    }

    private var activeLabel: some View {
        Label("Active", systemImage: "checkmark.circle.fill")
            .font(WaveFont.detail)
            .foregroundStyle(Color.waveSuccess)
    }

    private func useWhisper() {
        if appState.transcriptionProvider == .local {
            Task { await appState.loadSelectedModel() }
        } else {
            appState.transcriptionProvider = .local
        }
    }

    // MARK: - FluidAudio row

    @ViewBuilder
    private func fluidAudioRow(_ model: FluidAudioModel) -> some View {
        let isCurrent = appState.transcriptionProvider == .fluidAudio && appState.fluidAudioModel == model
        let isDownloaded = appState.fluidAudioService.isDownloaded(model)

        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name)
                    .font(WaveFont.bodyEmphasis)
                Text(model.detail)
                    .font(WaveFont.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isCurrent, let progress = appState.fluidAudioDownloadProgress {
                HStack(spacing: 8) {
                    ProgressView(value: progress)
                        .frame(width: 60)
                    Text("\(Int(progress * 100))%")
                        .font(WaveFont.caption.monospacedDigit())
                }
            } else if isCurrent && appState.isFluidAudioLoading {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Preparing\u{2026}")
                        .font(WaveFont.caption)
                        .foregroundStyle(.secondary)
                }
                .help("macOS prepares a new model once. It can take a minute or two.")
            } else if isCurrent && appState.isFluidAudioLoaded {
                HStack(spacing: 8) {
                    Label("Active", systemImage: "checkmark.circle.fill")
                        .font(WaveFont.detail)
                        .foregroundStyle(Color.waveSuccess)
                    Button(action: { appState.deleteFluidAudio(model) }) {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.waveIconDestructive)
                }
            } else {
                HStack(spacing: 6) {
                    Button(isDownloaded ? "Use" : "Download") { appState.selectFluidAudio(model) }
                        .buttonStyle(.wave)
                        .disabled(!isDownloaded && appState.offlineMode)
                        .help(!isDownloaded && appState.offlineMode ? "Turn off offline mode to download" : "")
                    if isDownloaded {
                        Button(action: { appState.deleteFluidAudio(model) }) {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.waveIconDestructive)
                    }
                }
            }
        }
        .waveCard(tint: isCurrent ? .brand : nil)
    }

    // MARK: - Local model row

    @ViewBuilder
    private func modelRow(_ model: WhisperModel) -> some View {
        let isDownloaded = appState.modelManager.isDownloaded(model)
        let isSelected = appState.transcriptionProvider == .local
            && appState.modelManager.selectedModelPath == appState.modelManager.fileURL(for: model).path
        let isDownloading = appState.modelManager.downloadingModelId == model.id.uuidString

        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(model.name)
                        .font(WaveFont.bodyEmphasis)
                    Text(model.size)
                        .font(WaveFont.caption)
                        .foregroundStyle(.secondary)
                }
                Text(model.type)
                    .font(WaveFont.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isSelected {
                HStack(spacing: 8) {
                    Label("Active", systemImage: "checkmark.circle.fill")
                        .font(WaveFont.detail)
                        .foregroundStyle(Color.waveSuccess)
                    Button(action: {
                        appState.modelManager.deleteModel(model)
                        appState.transcriptionService.unloadModel()
                        appState.isModelLoaded = false
                    }) {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.waveIconDestructive)
                }
            } else if isDownloaded {
                HStack(spacing: 6) {
                    Button("Use") {
                        appState.modelManager.selectModel(model)
                        useWhisper()
                    }
                    .buttonStyle(.wave)
                    Button(action: { appState.modelManager.deleteModel(model) }) {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.waveIconDestructive)
                }
            } else if isDownloading {
                let progress = appState.modelManager.downloadProgress[model.id.uuidString] ?? 0
                HStack(spacing: 8) {
                    ProgressView(value: progress)
                        .frame(width: 60)
                    Text("\(Int(progress * 100))%")
                        .font(WaveFont.caption.monospacedDigit())
                    Button(action: { appState.modelManager.cancelDownload() }) {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.waveIcon)
                }
            } else {
                Button("Download") {
                    appState.downloadWhisperModel(model)
                }
                .buttonStyle(.wave)
                .disabled(appState.offlineMode)
                .help(appState.offlineMode ? "Turn off offline mode to download" : "")
            }
        }
        .waveCard()
    }
}
