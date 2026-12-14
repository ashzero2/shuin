import Carbon.HIToolbox

/// One system-wide shortcut. Carbon's hot keys need no Accessibility permission, unlike event taps.
@MainActor
final class GlobalHotKey {
    private static var nextID: UInt32 = 1
    private let id: UInt32
    nonisolated(unsafe) private var ref: EventHotKeyRef?
    nonisolated(unsafe) private var handler: EventHandlerRef?
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        id = Self.nextID
        Self.nextID += 1
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }

    /// False when another app (or another hot key here) already owns the combination.
    @discardableResult
    func register(code: UInt32, modifiers: UInt32) -> Bool {
        unregister()
        if handler == nil {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(
                GetApplicationEventTarget(),
                { _, event, context in
                    guard let event, let context else { return OSStatus(eventNotHandledErr) }
                    var pressed = EventHotKeyID()
                    GetEventParameter(
                        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                        MemoryLayout<EventHotKeyID>.size, nil, &pressed)
                    let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(context).takeUnretainedValue()
                    guard pressed.id == hotKey.id else { return OSStatus(eventNotHandledErr) }
                    DispatchQueue.main.async { MainActor.assumeIsolated { hotKey.action() } }
                    return noErr
                }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        }
        let hotKeyID = EventHotKeyID(signature: OSType(0x5348_4E43), id: id)  // "SHNC"
        return RegisterEventHotKey(code, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref) == noErr
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
    }
}
