// Run with swiftc Sentry/Managers/FrostInputFilter.swift Tests/FrostInputFilterTests.swift -o /tmp/frost-tests && /tmp/frost-tests
import Carbon
import CoreGraphics

@main
struct FrostInputFilterTests {
    static func main() {
        // No event tap is installed and no events are posted to the desktop.
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_F), keyDown: true)!
        func check(_ type: CGEventType, _ expected: FrostInputFilter.Action) {
            precondition(FrostInputFilter.action(for: type, event: event) == expected, "Unexpected action for \(type)")
        }

        event.flags = []
        check(.mouseMoved, .forward)
        for type: CGEventType in [.leftMouseDragged, .rightMouseDragged, .otherMouseDragged] {
            check(type, .move)
        }
        for type: CGEventType in [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
                                  .otherMouseDown, .otherMouseUp, .scrollWheel, .flagsChanged, .keyDown, .keyUp] {
            check(type, .discard)
        }
        event.flags = [.maskAlternate, .maskShift, .maskAlphaShift]
        check(.keyDown, .showLock)
        check(.keyUp, .discard)
        event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        check(.keyDown, .discard)
        event.setIntegerValueField(.keyboardEventAutorepeat, value: 0)
        event.flags = [.maskCommand, .maskControl]
        check(.keyDown, .discard)
        event.setIntegerValueField(.keyboardEventKeycode, value: Int64(kVK_ANSI_Q))
        check(.keyDown, .lockMac)
        event.flags = [.maskCommand]
        check(.keyDown, .discard)
        print("Frost input tests passed")
    }
}
