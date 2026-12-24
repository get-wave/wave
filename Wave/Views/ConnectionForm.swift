import SwiftUI

/// The fields that connect a provider, shown in the Connections sheet and wherever someone picks
/// a provider they haven't connected yet.
struct ConnectionForm: View {
    let provider: AIProvider
    let actionTitle: String
    let onConnected: () -> Void

    @Environment(AppState.self) private var appState
    @State private var key = ""
    @State private var baseURL = ""
    @State private var problem: String?
    @State private var isChecking = false

    var body: some View {
        VStack(alignment: .leading, spacing: WaveSpacing.item) {
            if provider == .custom {
                TextField("Base URL (https://host/v1)", text: $baseURL)
                    .textFieldStyle(.roundedBorder)
                    .font(WaveFont.mono)
            }
            if provider.acceptsAPIKey {
                SecureField(provider.keyPlaceholder, text: $key)
                    .textFieldStyle(.roundedBorder)
                    .font(WaveFont.mono)
                    .onSubmit { if canConnect { connect() } }
            }
            Text(problem ?? hint)
                .font(WaveFont.caption)
                .foregroundStyle(problem == nil ? .secondary : Color.waveDanger)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                if let url = provider.setupURL {
                    Link(provider.runsOnThisMac ? "Get \(provider.displayName)" : "Get a key", destination: url)
                        .buttonStyle(.waveSubtle)
                }
                Spacer()
                if isChecking { ProgressView().controlSize(.small) }
                Button(actionTitle) { connect() }
                    .buttonStyle(.wavePrimary)
                    .disabled(!canConnect)
            }
        }
        .onAppear(perform: reset)
        .onChange(of: provider) { reset() }
    }

    private var hint: String {
        provider.runsOnThisMac
            ? "Runs on this Mac, so there's no key and nothing leaves it."
            : "Your key is stored in the macOS Keychain and only sent to \(provider == .custom ? "this address" : provider.displayName)."
    }

    private var canConnect: Bool {
        !isChecking
            && !(provider.requiresAPIKey && key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            && !(provider == .custom && baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    private func reset() {
        key = appState.apiKey(for: provider)
        baseURL = appState.customBaseURL
        problem = nil
    }

    private func connect() {
        isChecking = true
        problem = nil
        let target = provider
        Task {
            let result = await appState.connect(target, apiKey: key, baseURL: baseURL)
            isChecking = false
            guard target == provider else { return }
            problem = result
            if result == nil { onConnected() }
        }
    }
}

/// Adds a connection, or edits and removes an existing one.
struct ConnectionSheet: View {
    let provider: AIProvider

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingRemoval = false

    var body: some View {
        let isEditing = appState.isConnected(provider)

        return VStack(alignment: .leading, spacing: WaveSpacing.section) {
            HStack {
                Text(isEditing ? provider.displayName : "Connect \(provider.displayName)")
                    .font(WaveFont.sheetTitle)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(WaveFont.dismissIcon)
                }
                .buttonStyle(.waveIcon)
            }
            ConnectionForm(provider: provider, actionTitle: isEditing ? (provider.runsOnThisMac ? "Check Again" : "Save") : "Connect") {
                dismiss()
            }
            if isEditing {
                Button("Remove Connection", role: .destructive) { isConfirmingRemoval = true }
                    .buttonStyle(.waveIconDestructive)
                    .confirmationDialog("Remove \(provider.displayName)?", isPresented: $isConfirmingRemoval) {
                        Button("Remove", role: .destructive) {
                            appState.disconnect(provider)
                            dismiss()
                        }
                    } message: {
                        Text(removalMessage)
                    }
            }
        }
        .padding(WaveSpacing.sheet)
    }

    private var removalMessage: String {
        let key = provider.acceptsAPIKey ? "Its key is deleted from this Mac. " : ""
        switch appState.uses(of: provider) {
        case ["Speech", "AI"]: return key + "Dictation, AI Mode and transforms stop working until you choose something else."
        case ["Speech"]: return key + "Dictation stops working until you choose another speech model."
        case ["AI"]: return key + "AI Mode and transforms stop working until you choose another AI model."
        default: return key + "Nothing uses it right now."
        }
    }
}
