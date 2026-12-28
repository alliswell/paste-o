import Carbon.HIToolbox

/// The system-wide ⇧⌥⌘V shortcut. Carbon's hot key API is still the one that needs no permission.
final class HotKey {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    /// Nil when another app already owns the shortcut.
    init?(action: @escaping () -> Void) {
        self.action = action
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                  eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<HotKey>.fromOpaque(context!).takeUnretainedValue().action()
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)

        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_V), UInt32(shiftKey | optionKey | cmdKey),
            EventHotKeyID(signature: 0x5053_544F /* PSTO */, id: 1),
            GetApplicationEventTarget(), 0, &hotKey)
        guard status == noErr else { return nil }
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
