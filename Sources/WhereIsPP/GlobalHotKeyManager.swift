import Carbon
import Foundation

public enum HotKeyOption: String, CaseIterable, Sendable {
    case commandSpace
    case optionSpace
    case controlSpace

    public var displayName: String {
        switch self {
        case .commandSpace: return "⌘Space"
        case .optionSpace: return "⌥Space"
        case .controlSpace: return "⌃Space"
        }
    }

    public var keyCode: UInt32 {
        UInt32(kVK_Space)
    }

    public var modifiers: UInt32 {
        switch self {
        case .commandSpace: return UInt32(cmdKey)
        case .optionSpace: return UInt32(optionKey)
        case .controlSpace: return UInt32(controlKey)
        }
    }
}

@MainActor
final class GlobalHotKeyManager {
    private static let defaultsKey = "com.personal.whereispp.hotkey.v1"
    private static let hotKeySignature: OSType = 0x57495050 // "WIPP"
    private static let hotKeyIDValue: UInt32 = 1

    private static var activeCallback: (@MainActor () -> Void)?

    private nonisolated(unsafe) var eventHandlerRef: EventHandlerRef?
    private nonisolated(unsafe) var hotKeyRef: EventHotKeyRef?

    private(set) var currentOption: HotKeyOption
    private(set) var isRegistered: Bool = false
    private(set) var lastStatus: OSStatus = noErr

    init(onTrigger: @escaping @MainActor () -> Void) {
        let savedRaw = UserDefaults.standard.string(forKey: Self.defaultsKey)
        self.currentOption = savedRaw.flatMap(HotKeyOption.init(rawValue:)) ?? .commandSpace
        Self.activeCallback = onTrigger
        installEventHandler()
        register(option: currentOption)
    }

    func invalidate() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        isRegistered = false
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    @discardableResult
    func select(option: HotKeyOption) -> Bool {
        currentOption = option
        UserDefaults.standard.set(option.rawValue, forKey: Self.defaultsKey)
        return register(option: option)
    }

    @discardableResult
    func reregister() -> Bool {
        register(option: currentOption)
    }

    private func installEventHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                guard let event else { return OSStatus(eventNotHandledErr) }
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr, hotKeyID.signature == GlobalHotKeyManager.hotKeySignature else {
                    return OSStatus(eventNotHandledErr)
                }
                Task { @MainActor in
                    GlobalHotKeyManager.activeCallback?()
                }
                return noErr
            },
            1,
            &eventSpec,
            nil,
            &eventHandlerRef
        )

        if status != noErr {
            lastStatus = status
        }
    }

    @discardableResult
    private func register(option: HotKeyOption) -> Bool {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.hotKeyIDValue)
        var newRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            option.keyCode,
            option.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &newRef
        )

        lastStatus = status
        if status == noErr, let newRef {
            hotKeyRef = newRef
            isRegistered = true
            return true
        } else {
            isRegistered = false
            return false
        }
    }
}
