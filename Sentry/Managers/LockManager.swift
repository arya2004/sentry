//
//  LockManager.swift
//  Sentry
//
//  Created by Monu Kumar on 06/01/26.
//

import Cocoa
import ApplicationServices
import LocalAuthentication
import SwiftUI
import Combine
import IOKit
import IOKit.pwr_mgt

class LockManager: ObservableObject {
    
    static let shared = LockManager()
    
    @Published var isLocked = false
    @Published var canUseTouchID = false
    @Published var caffeineMode = false {
        didSet {
            updateCaffeineState()
        }
    }
    
    private var windows: [NSScreen: NSWindow] = [:]
    private var frost: FrostInputFilter?
    private var lockActivity: NSObjectProtocol?
    private var caffeineActivity: NSObjectProtocol?
    
    private var authContext: LAContext?
    
    private var isStarting = false
    
    private var lockAssertionID: IOPMAssertionID = 0
    private var caffeineDisplayAssertionID: IOPMAssertionID = 0
    private var caffeineSystemAssertionID: IOPMAssertionID = 0
    
    private init() {
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(systemScreenDidLock),
            name: Notification.Name("com.apple.screenIsLocked"),
            object: nil
        )
        
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(systemScreenDidUnlock),
            name: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidBecomeKey),
            name: NSWindow.didBecomeKeyNotification,
            object: nil
        )
    }
    
    @objc private func screenParametersDidChange() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.isLocked else { return }
            self.refreshWindows(killAll: true)
        }
    }
    
    @objc private func systemScreenDidLock() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            if self.frost != nil { self.unlock() }
            if SettingsManager.shared.lockBehavior == .system {
                guard !self.isLocked else { return }
                self.isLocked = true
                
                // Delay window presentation to ensure macOS lockscreen transition has fully finished
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                    guard let self = self, self.isLocked else { return }
                    
                    if self.lockAssertionID == 0 {
                        self.lockAssertionID = self.createAssertion(
                            type: kIOPMAssertionTypeNoDisplaySleep,
                            reason: "Sentry Lock Screen"
                        )
                    }
                    
                    self.refreshWindows(killAll: true)
                }
            } else {
                self.invalidateAuthContext()
                self.unlock()
            }
        }
    }
    
    @objc private func systemScreenDidUnlock() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if SettingsManager.shared.lockBehavior == .system {
                self.unlock()
            }
        }
    }
    
    @objc private func windowDidBecomeKey(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.isLocked, !self.isStarting else { return }
            if self.frost != nil || SettingsManager.shared.lockBehavior == .custom {
                self.authenticate()
            }
        }
    }
    
    private func invalidateAuthContext() {
        self.authContext?.invalidate()
        self.authContext = nil
    }
    
    private func createPanel(for screen: NSScreen) -> NSPanel {
        let isSystem = SettingsManager.shared.lockBehavior == .system
        let frame: NSRect
        if isSystem {
            frame = screen.frame.insetBy(dx: screen.frame.width * 0.2, dy: screen.frame.height * 0.2)
        } else {
            frame = screen.frame
        }
        
        let panel = LockPanel(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.backgroundColor = isSystem ? .clear : .black
        panel.isOpaque = !isSystem
        panel.hasShadow = false
        panel.ignoresMouseEvents = isSystem
        panel.hidesOnDeactivate = false
        
        let hostingView = NSHostingView(rootView: LockView())
        panel.contentView = hostingView
        
        return panel
    }
    
    private func refreshWindows(killAll: Bool = false) {
        guard frost == nil else { return }
        windows.forEach { screen, window in
            if killAll || !NSScreen.screens.contains(
                where: { $0 == screen}
            ) {
                window.close()
                
                windows.removeValue(
                    forKey: screen
                )
            }
        }
        
        let isSystem = SettingsManager.shared.lockBehavior == .system
        NSScreen.screens.forEach { screen in
            var panel: NSWindow! = windows[screen]
            
            if panel == nil {
                panel = createPanel(for: screen)
            }
            
            let frame = isSystem ? screen.frame.insetBy(dx: screen.frame.width * 0.2, dy: screen.frame.height * 0.2) : screen.frame
            panel.setFrame(frame, display: true)
            
            panel.orderFrontRegardless()
            
            windows[screen] = panel
            
            WindowManager.shared?.moveToLockScreen(panel)
        }
    }
    
    private func beginLockActivity() {
        guard lockActivity == nil else { return }
        lockActivity = ProcessInfo.processInfo.beginActivity(
            options: [.idleDisplaySleepDisabled, .idleSystemSleepDisabled],
            reason: "Sentry Lock Screen"
        )
    }

    func startFrost() {
        guard !isLocked else { return }
        let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        guard AXIsProcessTrustedWithOptions(prompt as CFDictionary) else { return }

        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: "hasSeenFrostTouchID") {
            let alert = NSAlert()
            alert.messageText = "Start Frost Mode?"
            alert.informativeText = "Your screen stays visible and the pointer moves. Typing, clicks and scrolling are blocked. Rest your finger on Touch ID to unlock directly. If Touch ID is unavailable or canceled, press Option–Shift–F for your usual lock screen or Control–Command–Q to lock macOS."
            alert.addButton(withTitle: "Start Frost")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }

        guard !isLocked else { return }
        let filter = FrostInputFilter { [weak self] action in
            guard let self, self.frost != nil else { return }
            if action == .lockMac {
                self.lockmacOS()
            } else {
                self.showRecoveryLock()
            }
        }
        do {
            try filter.start()
        } catch {
            let alert = NSAlert()
            alert.messageText = "Frost Mode couldn’t start"
            alert.informativeText = error.localizedDescription
            alert.runModal()
            return
        }
        frost = filter
        defaults.set(true, forKey: "hasSeenFrostTouchID")
        lock()
    }

    func lock() {
        guard !isLocked else { return }
        if frost == nil && SettingsManager.shared.lockBehavior == .system {
            lockmacOS()
            return
        }

        checkBiometricAvailability()
        beginLockActivity()
        if frost == nil { showOverlay() }

        isLocked = true
        isStarting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self, weak filter = frost] in
            guard let self, self.isLocked, self.isStarting, self.frost === filter else { return }
            self.isStarting = false
            self.authenticate()
        }
    }

    // Password entry needs the regular lock screen because Frost blocks typing.
    private func showRecoveryLock() {
        guard let frost else { return }
        if SettingsManager.shared.lockBehavior == .system {
            lockmacOS()
            return
        }
        invalidateAuthContext()
        isStarting = false
        self.frost = nil
        showOverlay()
        frost.stop()
        authenticate()
    }

    private func showOverlay() {
        let options: NSApplication.PresentationOptions = [
            .hideDock,
            .hideMenuBar,
            .disableProcessSwitching,
            .disableForceQuit,
            .disableSessionTermination,
            .disableHideApplication
        ]
        NSApp.presentationOptions = options
        NSApp.activate(ignoringOtherApps: true)

        self.refreshWindows(killAll: true)

        for window in windows.values {
            window.alphaValue = 0

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.5
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().alphaValue = 1
            }
        }
    }

    func lockmacOS() {
        let frameworkPath = "/System/Library/PrivateFrameworks/login.framework/login"
        if let handle = dlopen(frameworkPath, RTLD_LAZY) {
            if let symbol = dlsym(handle, "SACLockScreenImmediate") {
                typealias LockScreenFunction = @convention(c) () -> Int32
                let sacLockScreenImmediate = unsafeBitCast(symbol, to: LockScreenFunction.self)
                _ = sacLockScreenImmediate()
            }
            dlclose(handle)
        } else {
            // Fallback: Open ScreenSaverEngine
            let process = Process()
            process.launchPath = "/usr/bin/open"
            process.arguments = ["/System/Library/Frameworks/ScreenSaver.framework/Versions/A/Resources/ScreenSaverEngine.app"]
            try? process.run()
        }
    }
    
    func unlock() {
        guard isLocked else { return }
        
        isStarting = false
        invalidateAuthContext()
        if frost != nil || SettingsManager.shared.lockBehavior == .system {
            self.finishUnlock()
        } else {
            
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.5
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                for window in windows.values {
                    window.animator().alphaValue = 0
                }
            } completionHandler: { [weak self] in
                self?.finishUnlock()
            }
        }
    }
    
    private func finishUnlock() {
        if frost == nil && SettingsManager.shared.lockBehavior == .system {
            self.releaseAssertion(&self.lockAssertionID)
        } else {
            if let activity = lockActivity {
                ProcessInfo.processInfo.endActivity(activity)
                self.lockActivity = nil
            }
            if let frost {
                frost.stop()
                self.frost = nil
            } else {
                NSApp.presentationOptions = []
            }
        }
        
        windows.values.forEach { $0.close() }
        windows.removeAll()
        
        isLocked = false
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            WelcomeWindowManager.shared.bringToFrontIfOpen()
        }
    }
    
    func authenticate() {
        let context = LAContext()
        self.invalidateAuthContext()
        self.authContext = context
        var error: NSError?
        
        let reason = "Unlock to access your Mac"
        
        let completion: (Bool, Error?) -> Void = { [weak self, weak context] success, _ in
            DispatchQueue.main.async {
                guard let self, let context, self.authContext === context else { return }
                if success {
                    self.unlock()
                }
            }
        }
        
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason, reply: completion)
        } else if frost != nil {
            showRecoveryLock()
        } else {
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason, reply: completion)
        }
    }
    
    private func checkBiometricAvailability() {
        let context = LAContext()
        var error: NSError?
        let available = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        DispatchQueue.main.async {
            self.canUseTouchID = available
        }
    }
    
    func updateCaffeineState() {
        let settings = SettingsManager.shared
        if caffeineMode {
            // Display sleep prevention is ALWAYS enabled in Caffeine mode
            if caffeineDisplayAssertionID == 0 {
                caffeineDisplayAssertionID = createAssertion(
                    type: kIOPMAssertionTypeNoDisplaySleep,
                    reason: "Sentry Keep Awake Mode"
                )
            }
            
            // Optional: System sleep prevention (disablesleep 1)
            if settings.caffeinePreventSystemSleep {
                if caffeineSystemAssertionID == 0 {
                    caffeineSystemAssertionID = createAssertion(
                        type: kIOPMAssertionTypePreventSystemSleep,
                        reason: "Sentry Keep Awake Mode"
                    )
                }
            } else {
                releaseAssertion(&caffeineSystemAssertionID)
            }
            
            if let activity = caffeineActivity {
                ProcessInfo.processInfo.endActivity(activity)
                caffeineActivity = nil
            }
            
            var opts: ProcessInfo.ActivityOptions = [.idleDisplaySleepDisabled]
            if settings.caffeinePreventSystemSleep {
                opts.insert(.idleSystemSleepDisabled)
            }
            
            caffeineActivity = ProcessInfo.processInfo.beginActivity(
                options: opts,
                reason: "Sentry Keep Awake Mode"
            )
        } else {
            releaseAssertion(&caffeineDisplayAssertionID)
            releaseAssertion(&caffeineSystemAssertionID)
            if let activity = caffeineActivity {
                ProcessInfo.processInfo.endActivity(activity)
                caffeineActivity = nil
            }
        }
    }
    
    private func createAssertion(type: String, reason: String) -> IOPMAssertionID {
        var assertionID: IOPMAssertionID = 0
        let success = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID
        )
        return success == kIOReturnSuccess ? assertionID : 0
    }
    
    private func releaseAssertion(_ assertionID: inout IOPMAssertionID) {
        guard assertionID != 0 else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
    }
    
}

class LockPanel: NSPanel {
    override var canBecomeKey: Bool {
        return SettingsManager.shared.lockBehavior == .custom
    }
    override var canBecomeMain: Bool {
        return SettingsManager.shared.lockBehavior == .custom
    }
}
