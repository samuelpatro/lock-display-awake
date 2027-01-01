import Foundation
import IOKit.ps
import IOKit.pwr_mgt

let defaultMinutes = 30.0
let settings = UserDefaults(suiteName: "lock-display-awake")
let notificationPrefix = CommandLine.arguments.dropFirst().first ?? "com.apple.screenIs"

var holdUntil: Date?
var assertion: IOPMAssertionID?

func onCharger() -> Bool {
    let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    return IOPSGetProvidingPowerSourceType(info).takeUnretainedValue() as String == kIOPSACPowerValue
}

func release() {
    if let held = assertion { IOPMAssertionRelease(held) }
    assertion = nil
}

func update() {
    guard let remaining = holdUntil?.timeIntervalSinceNow, remaining > 0, onCharger() else {
        release()
        return
    }
    guard assertion == nil else { return }

    var id = IOPMAssertionID(0)
    let result = IOPMAssertionCreateWithDescription(
        kIOPMAssertPreventUserIdleDisplaySleep as CFString,
        "LockDisplayAwake" as CFString, nil, nil, nil,
        remaining, kIOPMAssertionTimeoutActionRelease as CFString, &id)
    if result == kIOReturnSuccess {
        assertion = id
    } else {
        NSLog("Could not keep the display on: \(result)")
    }
}

func screenLocked() {
    let configured = settings?.double(forKey: "minutes") ?? 0
    let minutes = configured > 0 ? configured : defaultMinutes
    release()
    holdUntil = Date(timeIntervalSinceNow: minutes * 60)
    update()
}

func screenUnlocked() {
    holdUntil = nil
    update()
}

let center = DistributedNotificationCenter.default()
center.addObserver(forName: .init(notificationPrefix + "Locked"), object: nil, queue: .main) { _ in screenLocked() }
center.addObserver(forName: .init(notificationPrefix + "Unlocked"), object: nil, queue: .main) { _ in screenUnlocked() }

if let source = IOPSNotificationCreateRunLoopSource({ _ in update() }, nil)?.takeRetainedValue() {
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
}

RunLoop.main.run()
