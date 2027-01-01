import Foundation
import IOKit.ps
import IOKit.pwr_mgt

let settings = UserDefaults(suiteName: "local.lock-display-awake")
let prefix = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "com.apple.screenIs"
var assertion = IOPMAssertionID(0)

func onCharger() -> Bool {
    let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    return IOPSGetProvidingPowerSourceType(info).takeUnretainedValue() as String == kIOPSACPowerValue
}

func release() {
    guard assertion != 0 else { return }
    IOPMAssertionRelease(assertion)
    assertion = 0
}

func hold() {
    release()
    guard onCharger() else { return }
    let configured = settings?.double(forKey: "minutes") ?? 0
    let minutes = configured > 0 ? configured : 30
    let result = IOPMAssertionCreateWithDescription(
        kIOPMAssertPreventUserIdleDisplaySleep as CFString,
        "LockDisplayAwake" as CFString, nil, nil, nil,
        minutes * 60, kIOPMAssertionTimeoutActionRelease as CFString, &assertion)
    if result != kIOReturnSuccess {
        assertion = 0
        NSLog("Could not keep display awake: \(result)")
    }
}

let center = DistributedNotificationCenter.default()
center.addObserver(forName: .init(prefix + "Locked"), object: nil, queue: .main) { _ in hold() }
center.addObserver(forName: .init(prefix + "Unlocked"), object: nil, queue: .main) { _ in release() }

if let source = IOPSNotificationCreateRunLoopSource({ _ in
    if !onCharger() { release() }
}, nil)?.takeRetainedValue() {
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
}
RunLoop.main.run()
