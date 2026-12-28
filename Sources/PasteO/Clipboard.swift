import AppKit
import PasteOCore

/// Watches the clipboard. macOS sends no notification for copies, so this polls a counter,
/// and reads the contents only when the counter changes.
final class Clipboard {
    private let pasteboard = NSPasteboard.general
    private var lastChange: Int
    private var timer: Timer?
    var onCopy: ((String) -> Void)?

    init() { lastChange = pasteboard.changeCount }

    func start() {
        // Offer whatever is already on the clipboard as the first item.
        read()
        let timer = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in self?.check() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Picks up a copy made since the last poll.
    func check() {
        guard pasteboard.changeCount != lastChange else { return }
        lastChange = pasteboard.changeCount
        read()
    }

    /// True when "Paste from Other Apps" in System Settings stops background reads.
    var isBlocked: Bool {
        if #available(macOS 15.4, *) {
            return pasteboard.accessBehavior == .ask || pasteboard.accessBehavior == .alwaysDeny
        }
        return false
    }

    func writePlain(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        lastChange = pasteboard.changeCount
    }

    private func read() {
        guard !isBlocked,
              PasteboardPolicy.shouldRecord(types: (pasteboard.types ?? []).map(\.rawValue)),
              let text = plainText()
        else { return }
        onCopy?(text)
    }

    private func plainText() -> String? {
        if let text = pasteboard.string(forType: .string) { return text }
        // Some apps offer rich text without a plain version.
        return pasteboard.data(forType: .rtf)
            .flatMap { NSAttributedString(rtf: $0, documentAttributes: nil)?.string }
    }
}
