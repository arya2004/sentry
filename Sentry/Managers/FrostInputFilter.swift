import Carbon
import CoreGraphics
import Foundation

/// Installed only during Frost. Pointer movement goes straight to the live desktop.
final class FrostInputFilter {
    enum Action {
        case forward, move, discard, showLock, lockMac
    }

    nonisolated static func action(for type: CGEventType, event: CGEvent) -> Action {
        switch type {
        case .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            return .move
        case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
             .otherMouseDown, .otherMouseUp, .scrollWheel, .flagsChanged, .keyUp:
            return .discard
        case .keyDown:
            guard event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return .discard }
            let modifiers = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
            let key = event.getIntegerValueField(.keyboardEventKeycode)
            if modifiers == [.maskAlternate, .maskShift], key == kVK_ANSI_F { return .showLock }
            if modifiers == [.maskCommand, .maskControl], key == kVK_ANSI_Q { return .lockMac }
            return .discard
        default:
            return .forward
        }
    }

    private var tap: CFMachPort?
    private let onExit: (Action) -> Void

    init(onExit: @escaping (Action) -> Void) {
        self.onExit = onExit
    }

    enum StartError: LocalizedError {
        case secureInput, tapUnavailable

        var errorDescription: String? {
            switch self {
            case .secureInput:
                return "Secure Input can block the exit shortcut. Leave any password field or turn off Secure Keyboard Entry in the active app, then try again."
            case .tapUnavailable:
                return "Input is still enabled. Check Sentry’s Accessibility permission in System Settings, then restart Sentry."
            }
        }
    }

    func start() throws {
        guard !IsSecureEventInputEnabled() else { throw StartError.secureInput }
        let types: [CGEventType] = [
            .keyDown, .keyUp, .flagsChanged, .scrollWheel,
            .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged
        ]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, info in
                let filter = Unmanaged<FrostInputFilter>.fromOpaque(info!).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    DispatchQueue.main.async { [weak filter] in
                        guard let filter, !filter.enable() else { return }
                        filter.onExit(.showLock)
                    }
                    return nil
                }
                switch FrostInputFilter.action(for: type, event: event) {
                case .forward:
                    return Unmanaged.passUnretained(event)
                case .move:
                    event.type = .mouseMoved
                    return Unmanaged.passUnretained(event)
                case .discard:
                    return nil
                case let action:
                    DispatchQueue.main.async { [weak filter] in filter?.onExit(action) }
                    return nil
                }
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ), let source = CFMachPortCreateRunLoopSource(nil, port, 0) else { throw StartError.tapUnavailable }

        tap = port
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        guard enable() else {
            stop()
            throw StartError.tapUnavailable
        }
    }

    private func enable() -> Bool {
        guard let tap else { return false }
        CGEvent.tapEnable(tap: tap, enable: true)
        return CGEvent.tapIsEnabled(tap: tap)
    }

    func stop() {
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
    }
}
