import AppKit
import ApplicationServices
import Carbon.HIToolbox

struct PasteService {
    static func paste(text: String) {
        pasteViaKeyboard(text)
    }

    private static func pasteViaKeyboard(_ text: String) {
        let pasteboard = NSPasteboard.general

        // Preserve whatever was on the clipboard
        let previousItems = pasteboard.pasteboardItems?.compactMap { item -> [NSPasteboard.PasteboardType: Data]? in
            var dataMap: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) { dataMap[type] = data }
            }
            return dataMap.isEmpty ? nil : dataMap
        }

        pasteboard.clearContents()
        // Write with ConcealedType so clipboard managers skip recording this transient write
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        pasteboard.writeObjects([item])

        // Simulate Cmd+V
        let src = CGEventSource(stateID: .hidSystemState)
        let vKey = CGKeyCode(kVK_ANSI_V)
        let down = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: true)
        let up   = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: false)
        down?.flags = .maskCommand
        up?.flags   = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)

        // Restore clipboard after the keystroke has been processed
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            pasteboard.clearContents()
            if let items = previousItems, !items.isEmpty {
                for dataMap in items {
                    let newItem = NSPasteboardItem()
                    for (type, data) in dataMap { newItem.setData(data, forType: type) }
                    pasteboard.writeObjects([newItem])
                }
            }
        }
    }

    /// Waits (up to 500 ms) until no modifier key is physically held, so a still-held
    /// shortcut key can't combine with the synthetic Cmd+V. Returns at once in the usual case.
    @MainActor
    static func waitForModifierKeysReleased() async {
        let modifiers: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift, .maskSecondaryFn]
        let deadline = Date().addingTimeInterval(0.5)
        while !CGEventSource.flagsState(.hidSystemState).intersection(modifiers).isEmpty, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @MainActor
    static func getSelectedText() async -> String? {
        let pasteboard = NSPasteboard.general

        // Save current clipboard state
        let savedItems = pasteboard.pasteboardItems?.compactMap { item -> [NSPasteboard.PasteboardType: Data]? in
            var dataMap: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) { dataMap[type] = data }
            }
            return dataMap.isEmpty ? nil : dataMap
        }
        let savedChangeCount = pasteboard.changeCount

        // Brief pre-delay so the user's held hotkey modifier doesn't collide with
        // the synthetic Cmd+C (Electron/JVM apps read hardware modifier state directly).
        try? await Task.sleep(for: .milliseconds(20))

        // Simulate Cmd+C — works in every app (browsers, Electron, Terminal)
        let src = CGEventSource(stateID: .hidSystemState)
        let cKey = CGKeyCode(kVK_ANSI_C)
        let down = CGEvent(keyboardEventSource: src, virtualKey: cKey, keyDown: true)
        let up   = CGEvent(keyboardEventSource: src, virtualKey: cKey, keyDown: false)
        down?.flags = .maskCommand
        up?.flags   = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)

        // Poll the pasteboard up to ~300ms instead of a fixed sleep —
        // JVM/Electron apps can take 100–250ms to land on the system pasteboard.
        let pollStart = Date()
        let pollTimeout: TimeInterval = 0.3
        while pasteboard.changeCount == savedChangeCount,
              Date().timeIntervalSince(pollStart) < pollTimeout {
            try? await Task.sleep(for: .milliseconds(15))
        }

        // Only read if the clipboard actually changed (i.e. something was selected)
        let text: String?
        if pasteboard.changeCount != savedChangeCount {
            text = pasteboard.string(forType: .string)
        } else {
            text = nil
        }

        // Restore original clipboard
        pasteboard.clearContents()
        if let items = savedItems, !items.isEmpty {
            for dataMap in items {
                let newItem = NSPasteboardItem()
                for (type, data) in dataMap { newItem.setData(data, forType: type) }
                pasteboard.writeObjects([newItem])
            }
        }

        return text?.isEmpty == false ? text : nil
    }

    /// Chrome and Electron apps only expose their accessibility tree (and so
    /// their focused text field) once an assistive app asks for it.
    static func enableAccessibilityInFrontmostApp() {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetAttributeValue(element, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    /// The focused text field, unless it's a password field.
    static func focusedTextElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused else { return nil }
        let element = focused as! AXUIElement
        var subrole: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole)
        guard (subrole as? String) != kAXSecureTextFieldSubrole else { return nil }
        return element
    }

    /// The field's full text, when the app exposes it (many browsers and Electron apps don't).
    static func textValue(of element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value) == .success,
              let text = value as? String, text.count <= 200_000 else { return nil }
        return text
    }

    /// Returns true if the focused UI element accepts text input
    /// (e.g. user has cursor in a text field, text area, search bar).
    static func hasEditableFocus() -> Bool {
        enableAccessibilityInFrontmostApp()
        let systemWide = AXUIElementCreateSystemWide()
        var focusedElement: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedElement) == .success,
              let element = focusedElement else { return false }
        let axElement = element as! AXUIElement

        // Primary signal: role suggests an editable field
        var role: CFTypeRef?
        if AXUIElementCopyAttributeValue(axElement, kAXRoleAttribute as CFString, &role) == .success,
           let roleString = role as? String {
            let editableRoles: Set<String> = [
                "AXTextField",
                "AXTextArea",
                "AXComboBox",
                "AXSearchField",
            ]
            if editableRoles.contains(roleString) { return true }
        }

        // Fallback: element lets us set its value (works for some browser inputs)
        var settable: DarwinBoolean = false
        AXUIElementIsAttributeSettable(axElement, kAXValueAttribute as CFString, &settable)
        return settable.boolValue
    }
}
