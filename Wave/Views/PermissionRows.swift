import SwiftUI

/// The Allow rows for whichever permissions are missing. The parent polls and passes in the state.
struct PermissionRows: View {
    let micGranted: Bool
    let accessibilityGranted: Bool

    var body: some View {
        if !micGranted {
            row(icon: "mic.fill", label: "Microphone", detail: "Required to record speech") {
                Task { await PermissionService.requestMicrophoneAccess() }
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
            }
        }
        if !accessibilityGranted {
            row(icon: "hand.raised.fill", label: "Accessibility", detail: "Required for global shortcut") {
                PermissionService.requestAccessibility()
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            }
        }
    }

    private func row(icon: String, label: String, detail: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Color.waveWarning)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(WaveFont.bodyEmphasis)
                Text(detail)
                    .font(WaveFont.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Allow") { action() }
                .buttonStyle(.wave)
        }
        .waveCard(tint: .waveWarning)
    }
}
