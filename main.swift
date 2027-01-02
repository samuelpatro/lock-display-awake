import CoreGraphics
import Foundation
import IOKit.ps
import IOKit.pwr_mgt

let defaultMinutes = 30.0
let settings = UserDefaults(suiteName: "lock-display-awake")
let notificationPrefix = ProcessInfo.processInfo.environment["LOCK_DISPLAY_AWAKE_TEST_PREFIX"] ?? "com.apple.screenIs"

var isLocked = false
var displayWasOn = true
var holdUntil = Date.distantPast
var assertion: IOPMAssertionID?
let checkTimer = DispatchSource.makeTimerSource(queue: .main)

func onCharger() -> Bool {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return false }
    return source as String == kIOPSACPowerValue
}

func displayIsOn() -> Bool {
    CGDisplayIsAsleep(CGMainDisplayID()) == 0
}

func release() {
    if let held = assertion { IOPMAssertionRelease(held) }
    assertion = nil
}

func stop() {
    isLocked = false
    checkTimer.schedule(deadline: .distantFuture)
    release()
}

func startHoldPeriod() {
    let configured = settings?.double(forKey: "minutes") ?? 0
    let minutes = configured > 0 ? configured : defaultMinutes
    release()
    holdUntil = Date(timeIntervalSinceNow: minutes * 60)
}

func update() {
    guard isLocked else { return }
    let isOn = displayIsOn()
    if isOn && !displayWasOn { startHoldPeriod() }
    displayWasOn = isOn

    let remaining = holdUntil.timeIntervalSinceNow
    guard isOn, remaining > 0, onCharger() else {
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
    isLocked = true
    displayWasOn = true
    startHoldPeriod()
    // Wait before the first check: when the display turning off caused the lock, it can still report being on.
    checkTimer.schedule(deadline: .now() + 2, repeating: 10, leeway: .milliseconds(500))
}

if CommandLine.arguments.count > 1 {
    print("""
    Keeps the display on for 30 minutes after you lock your Mac or wake its lock screen, while on the charger.

    Start:            brew services start lock-display-awake
    Change the time:  defaults write lock-display-awake minutes -int 15
    """)
    exit([["-h"], ["--help"]].contains(Array(CommandLine.arguments.dropFirst())) ? 0 : 64)
}

checkTimer.setEventHandler { update() }
checkTimer.schedule(deadline: .distantFuture)
checkTimer.activate()

let center = DistributedNotificationCenter.default()
center.addObserver(forName: .init(notificationPrefix + "Locked"), object: nil, queue: .main) { _ in screenLocked() }
center.addObserver(forName: .init(notificationPrefix + "Unlocked"), object: nil, queue: .main) { _ in stop() }

if let source = IOPSCreateLimitedPowerNotification({ _ in update() }, nil)?.takeRetainedValue() {
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
}

RunLoop.main.run()
