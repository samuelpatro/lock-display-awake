import Foundation
import IOKit.ps
import IOKit.pwr_mgt

let idleSeconds = 10.0
let warmUpCycles = 5
let cycles = 20

struct Usage {
    let cpuMs: Double
    let wakeups: Double
    let footprintKB: Double
}

let helper = Process()
let prefix = "lock-display-awake.perf.\(getpid()).screenIs"
var failures = 0

func finish(_ code: Int32) -> Never {
    if helper.isRunning {
        helper.terminate()
        helper.waitUntilExit()
    }
    exit(code)
}

func abort(_ message: String) -> Never {
    print("ERROR \(message)")
    finish(2)
}

func usage() -> Usage {
    var info = rusage_info_v4()
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
            proc_pid_rusage(helper.processIdentifier, RUSAGE_INFO_V4, $0)
        }
    }
    guard result == 0 else { abort("the helper is not running") }
    var timebase = mach_timebase_info_data_t()
    mach_timebase_info(&timebase)
    let ticks = Double(info.ri_user_time + info.ri_system_time)
    return Usage(
        cpuMs: ticks * Double(timebase.numer) / Double(timebase.denom) / 1_000_000,
        wakeups: Double(info.ri_pkg_idle_wkups + info.ri_interrupt_wkups),
        footprintKB: Double(info.ri_phys_footprint) / 1024)
}

func holds() -> Int {
    var copy: Unmanaged<CFDictionary>?
    guard IOPMCopyAssertionsByProcess(&copy) == kIOReturnSuccess,
          let all = copy?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return 0 }
    let own = all[NSNumber(value: helper.processIdentifier)] ?? []
    return own.filter { $0[kIOPMAssertionNameKey] as? String == "LockDisplayAwake" }.count
}

func post(_ state: String, expectingHolds expected: Int) -> Double {
    let start = Date()
    DistributedNotificationCenter.default().postNotificationName(
        .init(prefix + state), object: nil, userInfo: nil, deliverImmediately: true)
    while holds() != expected {
        if Date().timeIntervalSince(start) > 5 { abort("no reaction to \(state) within 5 s") }
        usleep(500)
    }
    return Date().timeIntervalSince(start) * 1000
}

func check(_ name: String, _ value: Double, max limit: Double, _ unit: String) {
    let passed = value <= limit
    if !passed { failures += 1 }
    print("\(passed ? "PASS" : "FAIL") \(name): \(String(format: "%.2f", value)) \(unit) (max \(String(format: "%g", limit)))")
}

func checkIdle(_ name: String) {
    let before = usage()
    Thread.sleep(forTimeInterval: idleSeconds)
    let after = usage()
    check("\(name) CPU", after.cpuMs - before.cpuMs, max: 5, "ms in \(Int(idleSeconds)) s")
    check("\(name) wakeups", after.wakeups - before.wakeups, max: 5, "in \(Int(idleSeconds)) s")
}

func leakCount() -> Double {
    let leaks = Process()
    let output = Pipe()
    leaks.executableURL = URL(fileURLWithPath: "/usr/bin/leaks")
    leaks.arguments = ["\(helper.processIdentifier)"]
    leaks.standardOutput = output
    leaks.standardError = FileHandle.nullDevice
    do { try leaks.run() } catch { abort("could not run leaks: \(error)") }
    let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    leaks.waitUntilExit()
    guard let match = text.firstMatch(of: #/(\d+) leaks? for/#), let count = Double(match.1) else {
        abort("could not read the leaks report")
    }
    return count
}

let power = IOPSCopyPowerSourcesInfo().takeRetainedValue()
guard IOPSGetProvidingPowerSourceType(power).takeUnretainedValue() as String == kIOPSACPowerValue else {
    abort("connect the charger first, the helper does nothing on battery")
}

helper.executableURL = URL(fileURLWithPath: CommandLine.arguments[1])
helper.environment = ["LOCK_DISPLAY_AWAKE_TEST_PREFIX": prefix]
do { try helper.run() } catch { abort("could not start the helper: \(error)") }
Thread.sleep(forTimeInterval: 2)

checkIdle("Unlocked")
_ = post("Locked", expectingHolds: 1)
Thread.sleep(forTimeInterval: 1)
checkIdle("Locked")
_ = post("Unlocked", expectingHolds: 0)

for _ in 0..<warmUpCycles {
    _ = post("Locked", expectingHolds: 1)
    _ = post("Unlocked", expectingHolds: 0)
}
let before = usage()
var slowest = 0.0
for _ in 0..<cycles {
    slowest = max(slowest, post("Locked", expectingHolds: 1), post("Unlocked", expectingHolds: 0))
}
let after = usage()

check("Slowest reaction", slowest, max: 3000, "ms")
check("CPU per lock and unlock", (after.cpuMs - before.cpuMs) / Double(cycles), max: 5, "ms")
check("Memory", after.footprintKB, max: 8192, "KB")
check("Memory growth", after.footprintKB - before.footprintKB, max: 256, "KB in \(cycles) locks")
check("Leaks", leakCount(), max: 0, "")

print(failures == 0 ? "All checks passed." : "\(failures) failed.")
finish(failures == 0 ? 0 : 1)
