import AppKit
import Carbon.HIToolbox

/// Presses ⌘V in the app you were using. Needs the Accessibility permission.
enum Paster {
    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Shows the macOS prompt that leads to the Accessibility setting.
    static func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// Waits for held shortcut keys to come up first. Otherwise the target app would see ⇧⌥⌘V.
    static func paste(attemptsLeft: Int = 40) {
        let held = CGEventSource.flagsState(.combinedSessionState)
            .intersection([.maskShift, .maskAlternate, .maskControl, .maskCommand])
        guard held.isEmpty || attemptsLeft == 0 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                paste(attemptsLeft: attemptsLeft - 1)
            }
            return
        }
        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source,
                                virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: down)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }
}
