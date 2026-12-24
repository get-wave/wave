import SwiftUI

@main
struct WaveApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var appState: AppState
    @Environment(\.openWindow) private var openWindow

    init() {
        LegacyBundleMigration.run()
        _appState = State(initialValue: AppState())
    }

    var body: some Scene {
        Window("Wave", id: "main") {
            HomeView()
                .environment(appState)
        }
        .defaultSize(width: 520, height: 440)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .textFormatting) {}
            CommandGroup(replacing: .toolbar) {}
            CommandGroup(replacing: .windowSize) {}
            CommandGroup(replacing: .windowArrangement) {}
            CommandGroup(replacing: .help) {}
        }

        MenuBarExtra {
            switch appState.status {
            case .idle:
                if appState.isReady {
                    Label("Ready", systemImage: "checkmark.circle")
                } else {
                    Label("Not configured", systemImage: "exclamationmark.triangle")
                }
            case .recording:
                Label("Recording...", systemImage: "mic.fill")
            case .transcribing:
                Label("Transcribing...", systemImage: "brain")
            case .transforming:
                Label("Transforming...", systemImage: "wand.and.stars")
            case .error(let msg):
                Label(msg, systemImage: "exclamationmark.triangle")
            }

            Divider()

            Menu("Recent Transcriptions") {
                if appState.historyManager.records.isEmpty {
                    Text("No transcriptions yet")
                } else {
                    ForEach(appState.historyManager.records.prefix(7)) { record in
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(record.text, forType: .string)
                        } label: {
                            Text(record.text.count > 40 ? String(record.text.prefix(40)) + "…" : record.text)
                        }
                    }
                    Divider()
                    Button("Clear History...") {
                        let alert = NSAlert()
                        alert.messageText = "Clear transcription history?"
                        alert.informativeText = "This cannot be undone."
                        alert.alertStyle = .warning
                        alert.addButton(withTitle: "Clear")
                        alert.addButton(withTitle: "Cancel")
                        if alert.runModal() == .alertFirstButtonReturn {
                            appState.historyManager.clearAll()
                        }
                    }
                }
            }

            Divider()

            Button("Check for Updates...") {
                UpdaterService.shared.checkForUpdates()
            }
            .disabled(!UpdaterService.shared.isAvailable)

            Divider()

            Button("Settings...") {
                appState.pendingNavSelection = .general
                openMainWindow()
            }
            .keyboardShortcut(",", modifiers: .command)

            Divider()

            Button("Quit Wave") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        } label: {
            Image("MenuBarIcon")
                .renderingMode(.template)
        }
    }

    /// Reliably shows the main window from MenuBarExtra.
    /// Works around SwiftUI `Window` scene + `openWindow(id:)` re-open bugs
    /// by finding and re-showing an existing window via AppKit first,
    /// falling back to `openWindow` only for the very first launch.
    private func openMainWindow() {
        // Find an existing window for the main scene (may be hidden/closed)
        let existing = NSApp.windows.first { window in
            // SwiftUI-created window titles match the Scene title; also check identifier
            window.title == "Wave" || window.identifier?.rawValue.contains("main") == true
        }

        NSApp.setActivationPolicy(.regular)

        if let window = existing {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }

        NSApp.activate(ignoringOtherApps: true)
    }
}

/// Wave's bundle ID was io.monawwar.wave until 0.6.0. On first launch under the new ID, copy over
/// settings, API keys and downloaded models, which macOS files under the bundle ID.
enum LegacyBundleMigration {
    private static let doneKey = "migratedFromLegacyBundleID"

    static func run() {
        let defaults = UserDefaults.standard
        guard let newID = Bundle.main.bundleIdentifier, !defaults.bool(forKey: doneKey) else { return }
        defer { defaults.set(true, forKey: doneKey) }
        let oldID = newID.replacingOccurrences(of: "io.github.get-wave.wave", with: "io.monawwar.wave")
        guard oldID != newID, let oldSettings = defaults.persistentDomain(forName: oldID) else { return }

        for (key, value) in oldSettings where defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
        }
        for provider in AIProvider.allCases where KeychainService.string(for: provider.keychainAccount) == nil {
            if let key = KeychainService.string(for: provider.keychainAccount, service: oldID) {
                KeychainService.set(key, for: provider.keychainAccount)
            }
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let newFolder = support.appendingPathComponent("io.github.get-wave.wave")
        if !FileManager.default.fileExists(atPath: newFolder.path) {
            try? FileManager.default.moveItem(at: support.appendingPathComponent("io.monawwar.wave"), to: newFolder)
        }
        // The selected Whisper model is saved as a full path, so point it at the moved folder.
        if let path = defaults.string(forKey: "selectedModelPath") {
            let moved = path.replacingOccurrences(of: "/Application Support/io.monawwar.wave/", with: "/Application Support/io.github.get-wave.wave/")
            if FileManager.default.fileExists(atPath: moved) { defaults.set(moved, forKey: "selectedModelPath") }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        enforceSingleInstance()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        Task { @MainActor in
            UpdaterService.shared.start()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        // SwiftUI CommandGroup replacements leave empty menu headers on newer macOS.
        // Remove them directly via AppKit every time the app activates.
        guard let mainMenu = NSApp.mainMenu else { return }
        let remove = ["Format", "View", "File", "Window", "Help"]
        for title in remove {
            if let item = mainMenu.items.first(where: { $0.title == title }) {
                mainMenu.removeItem(item)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func enforceSingleInstance() {
        #if DEBUG
        return
        #endif

        guard let bundleID = Bundle.main.bundleIdentifier,
              !bundleID.hasSuffix(".debug") else { return }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != currentPID }
        guard let existing = others.first else { return }

        DispatchQueue.main.async {
            existing.activate(options: [.activateAllWindows])
            exit(0)
        }
    }
}
