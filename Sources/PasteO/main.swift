import AppKit
import PasteOCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let clipboard = Clipboard()
    private let picker = PickerPanel()
    private static let pinsKey = "pins"
    private var history = ClipHistory(pins: UserDefaults.standard.stringArray(forKey: AppDelegate.pinsKey) ?? [])
    private var hotKey: HotKey?
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "list.clipboard", accessibilityDescription: "Paste-O")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        clipboard.onCopy = { [weak self] in self?.history.add($0) }
        clipboard.start()
        picker.onPick = { [weak self] in self?.pastePlain($0.text) }
        picker.onTogglePin = { [unowned self] clip in
            history.togglePin(clip.text)
            UserDefaults.standard.set(history.pins.map(\.text), forKey: Self.pinsKey)
            return history
        }
        hotKey = HotKey { [weak self] in self?.togglePicker() }
        if !Paster.isAllowed { Paster.requestPermission() }
    }

    private func togglePicker() {
        if picker.isVisible { return picker.orderOut(nil) }
        clipboard.check()
        var notice: String?
        if clipboard.isBlocked {
            notice = "CLIPBOARD ACCESS IS OFF. FIX IT FROM THE MENU BAR ICON."
        } else if !Paster.isAllowed {
            notice = "AUTO-PASTE IS OFF. PICK ONE, THEN PRESS ⌘V."
        }
        picker.show(history, notice: notice)
    }

    private func pastePlain(_ text: String) {
        clipboard.writePlain(text)
        history.add(text)
        guard Paster.isAllowed else { return Paster.requestPermission() }
        // Give the keyboard back to the other app before pressing ⌘V in it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { Paster.paste() }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        clipboard.check()
        menu.removeAllItems()

        if clipboard.isBlocked { add("Turn On Clipboard Access…", #selector(openClipboardSettings), to: menu) }
        if !Paster.isAllowed { add("Turn On Auto-Paste…", #selector(openAccessibilitySettings), to: menu) }
        if hotKey == nil { menu.addItem(label("⇧⌥⌘V is taken by another app")) }
        if menu.numberOfItems > 0 { menu.addItem(.separator()) }

        let recent = history.clips.prefix(ClipHistory.pageSize)
        if !history.pins.isEmpty {
            menu.addItem(label("Pinned"))
            history.pins.forEach { addClip($0, to: menu) }
            menu.addItem(.separator())
        }
        menu.addItem(label(recent.isEmpty ? "Nothing copied yet" : "Recent"))
        recent.forEach { addClip($0, to: menu) }
        menu.addItem(.separator())
        if !recent.isEmpty { add("Clear Recent Copies", #selector(clearHistory), to: menu) }
        add("Open at Login", #selector(toggleLogin), to: menu).state =
            SMAppService.mainApp.status == .enabled ? .on : .off
        add("Quit Paste-O", #selector(quit), to: menu)
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func addClip(_ clip: Clip, to menu: NSMenu) {
        let title = clip.preview.count > 48 ? clip.preview.prefix(47) + "…" : clip.preview
        add(title, #selector(pasteFromMenu), to: menu).representedObject = clip.text
    }

    private func label(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    @objc private func pasteFromMenu(_ item: NSMenuItem) {
        if let text = item.representedObject as? String { pastePlain(text) }
    }
    @objc private func clearHistory() { history.clear() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func openClipboardSettings() { openPrivacy("Privacy_Pasteboard") }
    @objc private func openAccessibilitySettings() {
        Paster.requestPermission()
        openPrivacy("Privacy_Accessibility")
    }

    private func openPrivacy(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
