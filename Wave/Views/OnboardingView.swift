import SwiftUI
import Combine

struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @State private var step = 0
    @State private var micGranted = PermissionService.isMicrophoneAuthorized()
    @State private var accessibilityGranted = PermissionService.isAccessibilityGranted()
    @State private var tryText = ""
    @FocusState private var isTryFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Progress dots
            HStack(spacing: 8) {
                ForEach(0..<5) { i in
                    Circle()
                        .fill(i <= step ? Color.brand : Color.secondary.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }

            Spacer()

            switch step {
            case 0:
                welcomeStep
            case 1:
                microphoneStep
            case 2:
                accessibilityStep
            case 3:
                speechStep
            default:
                tryStep
            }

            Spacer()
        }
        .padding(WaveSpacing.sheet)
        .frame(width: 420, height: 380)
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            micGranted = PermissionService.isMicrophoneAuthorized()
            accessibilityGranted = PermissionService.isAccessibilityGranted()
        }
    }

    private var welcomeStep: some View {
        VStack(spacing: WaveSpacing.page) {
            header("waveform", "Welcome to Wave", "Speak anywhere you can type.\nLet's set things up.")
            Button("Get Started") { step = 1 }
                .buttonStyle(.wavePrimary)
        }
    }

    private var microphoneStep: some View {
        VStack(spacing: WaveSpacing.page) {
            header("mic.fill", "Microphone Access", "Wave needs your microphone to\nturn speech into text.")
            permissionButtons(granted: micGranted, action: "Grant Access", next: 2) {
                Task { micGranted = await PermissionService.requestMicrophoneAccess() }
            }
        }
    }

    private var accessibilityStep: some View {
        VStack(spacing: WaveSpacing.page) {
            header("hand.raised.fill", "Accessibility Access", "Required for the global shortcut and\nfor pasting into any app.")
            permissionButtons(granted: accessibilityGranted, action: "Open Settings", next: 3) {
                PermissionService.requestAccessibility()
            }
        }
    }

    private var speechStep: some View {
        VStack(spacing: WaveSpacing.page) {
            header("cpu", "Choose Your Speech Model", "You can change this any time in Models.")
            VStack(spacing: WaveSpacing.item) {
                HStack {
                    choiceLabel("Parakeet \u{00B7} recommended", "Fast and private, on your Mac. \(FluidAudioModel.ultra.detail).")
                    Spacer()
                    parakeetControl
                }
                .waveCard(tint: isUsingParakeet ? .brand : nil)

                HStack {
                    choiceLabel("Whisper or a cloud provider", "99 languages, including Hindi. Whisper runs on your Mac; Groq and OpenAI need your API key.")
                    Spacer()
                    Button("Open Models") {
                        appState.pendingNavSelection = .models
                        appState.completeOnboarding()
                    }
                    .buttonStyle(.wave)
                }
                .waveCard()
            }
            Button(isUsingParakeet || appState.isReady ? "Next" : "Skip") { step = 4 }
                .buttonStyle(isUsingParakeet || appState.isReady ? .wavePrimary : .waveSubtle)
        }
    }

    private var tryStep: some View {
        @Bindable var state = appState

        return VStack(spacing: WaveSpacing.page) {
            VStack(spacing: WaveSpacing.item) {
                Text(tryText.isEmpty ? "Try It" : "You're All Set")
                    .font(WaveFont.sheetTitle)
                Text(tryHint)
                    .font(WaveFont.detail)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            TextEditor(text: $tryText)
                .font(WaveFont.body)
                .scrollContentBackground(.hidden)
                .focused($isTryFocused)
                .waveField()
                .frame(height: 90)
                .onAppear { isTryFocused = true }
            Toggle("Share anonymous daily usage: words and features, never your text", isOn: $state.shareUsage)
                .toggleStyle(.checkbox)
                .font(WaveFont.caption)
                .foregroundStyle(.secondary)
            Button("Finish") { appState.completeOnboarding() }
                .buttonStyle(.wavePrimary)
        }
    }

    // MARK: - Pieces

    private var isUsingParakeet: Bool { appState.transcriptionProvider == .fluidAudio && appState.fluidAudioModel != .cohereNano }

    private var tryHint: String {
        if !tryText.isEmpty { return "It works the same way in every app." }
        if !micGranted || !accessibilityGranted { return "Dictation needs Microphone and Accessibility access.\nYou can allow both later in General." }
        if appState.isReady { return "Hold \(appState.shortcutDisplayString), say something, then let go." }
        if isUsingParakeet, appState.fluidAudioDownloadProgress != nil { return "Your speech model is still downloading. Wait here to try it,\nor finish now and it will keep downloading." }
        if isUsingParakeet, appState.isFluidAudioLoading { return "Your speech model is getting ready.\nThis can take a minute or two the first time." }
        return "Choose a speech model in Models to start dictating."
    }

    @ViewBuilder
    private var parakeetControl: some View {
        if isUsingParakeet, let progress = appState.fluidAudioDownloadProgress {
            ProgressView(value: progress)
                .frame(width: 60)
            Text("\(Int(progress * 100))%")
                .font(WaveFont.caption.monospacedDigit())
        } else if isUsingParakeet, appState.isFluidAudioLoaded {
            Label("Active", systemImage: "checkmark.circle.fill")
                .font(WaveFont.detail)
                .foregroundStyle(Color.waveSuccess)
        } else if isUsingParakeet, appState.isFluidAudioLoading {
            ProgressView().controlSize(.small)
            Text("Preparing\u{2026}")
                .font(WaveFont.caption)
                .foregroundStyle(.secondary)
        } else {
            // Also shown after a failed download, so it can be tried again.
            Button("Download") { appState.selectFluidAudio(.ultra) }
                .buttonStyle(.wavePrimary)
        }
    }

    private func choiceLabel(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(WaveFont.bodyEmphasis)
            Text(detail)
                .font(WaveFont.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func header(_ icon: String, _ title: String, _ detail: String) -> some View {
        VStack(spacing: WaveSpacing.card) {
            Image(systemName: icon)
                .font(WaveFont.heroIcon)
                .foregroundStyle(Color.brand)
            Text(title)
                .font(WaveFont.sheetTitle)
            Text(detail)
                .font(WaveFont.detail)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
    }

    private func permissionButtons(granted: Bool, action: String, next: Int, request: @escaping () -> Void) -> some View {
        HStack(spacing: WaveSpacing.card) {
            if granted {
                Label("Granted", systemImage: "checkmark.circle.fill")
                    .font(WaveFont.detail)
                    .foregroundStyle(Color.waveSuccess)
                Button("Next") { step = next }
                    .buttonStyle(.wavePrimary)
            } else {
                Button("Skip") { step = next }
                    .buttonStyle(.waveSubtle)
                Button(action) { request() }
                    .buttonStyle(.wavePrimary)
            }
        }
    }
}
