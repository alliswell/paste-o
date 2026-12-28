import AppKit
import Carbon.HIToolbox
import PasteOCore

/// The list that ⇧⌥⌘V opens. It takes the keyboard without activating Paste-O,
/// so the app you were typing in stays in front and gets the paste.
final class PickerPanel: NSPanel, NSWindowDelegate {
    private let list = PickerView()
    var onPick: ((Clip) -> Void)?
    /// Pins or unpins, and returns the updated history.
    var onTogglePin: ((Clip) -> ClipHistory)? {
        get { list.onTogglePin }
        set { list.onTogglePin = newValue }
    }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hasShadow = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        contentView = list
        delegate = self
        list.onPick = { [weak self] clip in
            self?.orderOut(nil)
            self?.onPick?(clip)
        }
    }

    override var canBecomeKey: Bool { true }

    func show(_ history: ClipHistory, notice: String?) {
        list.load(history, notice: notice)
        let size = list.fittingSize
        let screen = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        // Top edge stays put however many rows there are.
        let top = screen.maxY - screen.height * 0.2
        setFrame(NSRect(x: (screen.midX - size.width / 2).rounded(),
                        y: max(top - size.height, screen.minY).rounded(),
                        width: size.width, height: size.height), display: true)
        makeKeyAndOrderFront(nil)
        list.announceSelection()
    }

    func windowDidResignKey(_ notification: Notification) { orderOut(nil) }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown { handle(event) } else { super.sendEvent(event) }
    }

    // Number keys still work while ⌘ from the shortcut is held down.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return false }
        handle(event)
        return true
    }

    private func handle(_ event: NSEvent) {
        if Int(event.keyCode) == kVK_Escape { orderOut(nil) } else { list.handleKey(Int(event.keyCode)) }
    }
}

/// Drawn by hand: one ink on paper, ruled rows. The selected row is inverted and
/// carries an arrow, so it reads without color.
final class PickerView: NSView {
    var onPick: ((Clip) -> Void)?
    var onTogglePin: ((Clip) -> ClipHistory)?

    private var clips: [Clip] = []
    private var pinCount = 0
    private var notice: String?
    private var selection = PickerSelection(count: 0)
    private var openedAt = Date()

    private let width: CGFloat = 600
    private let barHeight: CGFloat = 34
    private let rowHeight: CGFloat = 36
    private let margin: CGFloat = 16

    private static let digitKeys = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
        kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]
    private static let keypadKeys = [
        kVK_ANSI_Keypad1, kVK_ANSI_Keypad2, kVK_ANSI_Keypad3, kVK_ANSI_Keypad4, kVK_ANSI_Keypad5,
        kVK_ANSI_Keypad6, kVK_ANSI_Keypad7, kVK_ANSI_Keypad8, kVK_ANSI_Keypad9,
    ]

    // Paper #F4EFE0 and ink #1A1A18, swapped in dark mode.
    private var isDark: Bool { effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }
    private let cream = NSColor(srgbRed: 0xF4 / 255, green: 0xEF / 255, blue: 0xE0 / 255, alpha: 1)
    private let black = NSColor(srgbRed: 0x1A / 255, green: 0x1A / 255, blue: 0x18 / 255, alpha: 1)
    private var paper: NSColor { isDark ? black : cream }
    private var ink: NSColor { isDark ? cream : black }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func load(_ history: ClipHistory, notice: String?) {
        clips = history.all
        pinCount = history.pins.count
        self.notice = notice
        selection = PickerSelection(count: clips.count)
        openedAt = Date()
        needsDisplay = true
    }

    /// Sized for the first page, so later, shorter pages don't make the panel jump.
    private var visibleRows: Int { min(max(clips.count, 1), ClipHistory.pageSize) }
    private var footerLines: Int { notice == nil ? 1 : 2 }

    override var fittingSize: NSSize {
        NSSize(width: width, height: barHeight * CGFloat(1 + footerLines) + rowHeight * CGFloat(visibleRows))
    }

    // MARK: Input

    func handleKey(_ key: Int) {
        if let row = Self.digitKeys.firstIndex(of: key) ?? Self.keypadKeys.firstIndex(of: key) {
            if selection.select(row: row) { pick() }
            return
        }
        switch key {
        case kVK_UpArrow: selection.move(by: -1)
        case kVK_DownArrow: selection.move(by: 1)
        case kVK_LeftArrow: selection.movePage(by: -1)
        case kVK_RightArrow: selection.movePage(by: 1)
        case kVK_ANSI_P: togglePin()
        case kVK_Return, kVK_ANSI_KeypadEnter: return pick()
        default: return
        }
        needsDisplay = true
        announceSelection()
    }

    override func mouseUp(with event: NSEvent) {
        let y = convert(event.locationInWindow, from: nil).y - barHeight
        guard y >= 0, selection.select(row: Int(y / rowHeight)) else { return }
        pick()
    }

    private func pick() {
        guard clips.indices.contains(selection.index) else { return }
        onPick?(clips[selection.index])
    }

    /// The selection follows the item to its new place.
    private func togglePin() {
        guard clips.indices.contains(selection.index), let onTogglePin else { return }
        let clip = clips[selection.index]
        let history = onTogglePin(clip)
        clips = history.all
        pinCount = history.pins.count
        selection = PickerSelection(count: clips.count,
                                    index: clips.firstIndex { $0.text == clip.text } ?? 0)
    }

    /// The rows are drawn, not real controls, so tell VoiceOver what is selected.
    func announceSelection() {
        guard let window else { return }
        let text = clips.isEmpty
            ? "Nothing copied yet"
            : "\(selection.index + 1) of \(clips.count). \(selection.index < pinCount ? "Pinned. " : "")\(clips[selection.index].preview.prefix(200))"
        NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [
            .announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        paper.setFill()
        bounds.fill()

        let range = selection.pageRange
        let position = clips.isEmpty ? "" : "\(range.lowerBound + 1)–\(range.upperBound) OF \(clips.count)"
        drawText("PASTE-O", in: bar(at: 0), weight: .bold, color: ink)
        drawText(position, in: bar(at: 0), color: ink, align: .right)
        rule(at: barHeight, thickness: 2)

        if clips.isEmpty {
            drawText("Nothing copied yet.", in: row(0).insetBy(dx: margin, dy: 0), size: 13, color: ink)
        }
        for (offset, index) in range.enumerated() {
            drawRow(offset, clip: clips[index], selected: index == selection.index, pinned: index < pinCount)
        }
        // A heavy rule marks where pins end and recent copies begin.
        if pinCount > range.lowerBound, pinCount < range.upperBound {
            rule(at: row(pinCount - range.lowerBound).minY - 1, thickness: 2)
        }

        let footer = barHeight + rowHeight * CGFloat(visibleRows)
        rule(at: footer, thickness: 2)
        let pages = selection.pageCount > 1 ? "   [←→] MORE" : ""
        let pin = selection.index < pinCount ? "   [P] UNPIN" : "   [P] PIN"
        drawText("[1–9] PASTE   [↑↓ ↩] SELECT, PASTE" + pin + pages, in: bar(at: footer), color: ink)
        drawText("[ESC] CLOSE", in: bar(at: footer), color: ink, align: .right)
        if let notice {
            rule(at: footer + barHeight, thickness: 1)
            drawText(notice, in: bar(at: footer + barHeight), weight: .bold, color: ink)
        }

        ink.setStroke()
        let border = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        border.lineWidth = 2
        border.stroke()
    }

    private func drawRow(_ offset: Int, clip: Clip, selected: Bool, pinned: Bool) {
        let rect = row(offset)
        if selected {
            ink.setFill()
            rect.fill()
        } else if offset > 0 {
            rule(at: rect.minY, thickness: 1, alpha: 0.35)
        }
        let color = selected ? paper : ink
        if selected { drawText("▸", in: column(rect, x: margin, width: 16), size: 13, color: color) }
        drawText("\(offset + 1)", in: column(rect, x: 36, width: 20), size: 13, weight: .bold, color: color)
        drawText(clip.preview, in: column(rect, x: 64, width: width - 64 - 72), size: 13, color: color)
        drawText(pinned ? "PIN" : ageLabel(from: clip.copiedAt, to: openedAt),
                 in: column(rect, x: width - margin - 48, width: 48),
                 weight: pinned ? .bold : .regular, color: color, align: .right)
    }

    private func bar(at y: CGFloat) -> NSRect {
        NSRect(x: margin, y: y, width: width - margin * 2, height: barHeight)
    }
    private func row(_ offset: Int) -> NSRect {
        NSRect(x: 0, y: barHeight + rowHeight * CGFloat(offset), width: width, height: rowHeight)
    }
    private func column(_ row: NSRect, x: CGFloat, width: CGFloat) -> NSRect {
        NSRect(x: x, y: row.minY, width: width, height: row.height)
    }

    private func rule(at y: CGFloat, thickness: CGFloat, alpha: CGFloat = 1) {
        ink.withAlphaComponent(alpha).setFill()
        NSRect(x: 0, y: y, width: width, height: thickness).fill(using: .sourceOver)
    }

    private func drawText(_ text: String, in rect: NSRect, size: CGFloat = 11,
                          weight: NSFont.Weight = .regular, color: NSColor,
                          align: NSTextAlignment = .left) {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        style.alignment = align
        let string = NSAttributedString(string: text, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: size, weight: weight),
            .foregroundColor: color, .paragraphStyle: style,
        ])
        let height = ceil(string.size().height)
        string.draw(with: NSRect(x: rect.minX, y: (rect.midY - height / 2).rounded(),
                                 width: rect.width, height: height),
                    options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}
