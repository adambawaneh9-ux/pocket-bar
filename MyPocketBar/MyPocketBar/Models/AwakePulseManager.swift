import Foundation
import AppKit
import IOKit.pwr_mgt
import IOKit.ps
import Darwin

enum AwakePreset: String, CaseIterable, Identifiable {
    case fifteen = "15m"
    case thirty = "30m"
    case hour = "1h"
    case indefinite = "Indefinite"

    var id: String { rawValue }

    var seconds: TimeInterval? {
        switch self {
        case .fifteen: return 15 * 60
        case .thirty: return 30 * 60
        case .hour: return 3600
        case .indefinite: return nil
        }
    }
}

struct SystemPulse {
    var batteryPercent: Int?
    var charging: Bool
    var powerLabel: String
    var memoryUsed: UInt64
    var memoryTotal: UInt64
    var localIP: String
}

final class AwakePulseManager: ObservableObject {
    @Published var isAwake = false
    @Published var preset: AwakePreset = .hour
    @Published var remaining: TimeInterval?
    @Published var pulse = SystemPulse(
        batteryPercent: nil,
        charging: false,
        powerLabel: "Unknown",
        memoryUsed: 0,
        memoryTotal: ProcessInfo.processInfo.physicalMemory,
        localIP: "—"
    )

    private var assertionID: IOPMAssertionID = 0
    private var endsAt: Date?
    private var ticker: Timer?
    private var pulseTimer: Timer?

    init() {
        refreshPulse()
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            self?.refreshPulse()
            self?.tickAwake()
        }
        RunLoop.main.add(t, forMode: .common)
        pulseTimer = t
    }

    deinit {
        disable()
        pulseTimer?.invalidate()
        ticker?.invalidate()
    }

    func enable() {
        disableAssertion()
        var id: IOPMAssertionID = 0
        let reason = "MyPocketBar Keep Awake" as CFString
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &id
        )
        guard result == kIOReturnSuccess else { return }
        assertionID = id
        isAwake = true
        if let seconds = preset.seconds {
            endsAt = Date().addingTimeInterval(seconds)
            remaining = seconds
        } else {
            endsAt = nil
            remaining = nil
        }
    }

    func disable() {
        disableAssertion()
        isAwake = false
        endsAt = nil
        remaining = nil
    }

    func toggle() {
        if isAwake { disable() } else { enable() }
    }

    func applyPreset(_ preset: AwakePreset) {
        self.preset = preset
        if isAwake { enable() }
    }

    var remainingText: String? {
        guard isAwake else { return nil }
        guard let remaining else { return "Indefinite" }
        let total = max(0, Int(remaining.rounded()))
        return String(format: "%d:%02d left", total / 60, total % 60)
    }

    func refreshPulse() {
        pulse = SystemPulse(
            batteryPercent: batteryInfo().percent,
            charging: batteryInfo().charging,
            powerLabel: batteryInfo().label,
            memoryUsed: memoryUsedBytes(),
            memoryTotal: ProcessInfo.processInfo.physicalMemory,
            localIP: localIPv4() ?? "—"
        )
    }

    private func tickAwake() {
        guard isAwake, let endsAt else { return }
        remaining = max(0, endsAt.timeIntervalSinceNow)
        if remaining ?? 1 <= 0 {
            disable()
        }
    }

    private func disableAssertion() {
        if assertionID != 0 {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
        }
    }

    private func batteryInfo() -> (percent: Int?, charging: Bool, label: String) {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let unmanagedList = IOPSCopyPowerSourcesList(blob) else {
            return (nil, false, "Power unknown")
        }
        let list = unmanagedList.takeRetainedValue() as [AnyObject]
        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(blob, source as CFTypeRef)?.takeUnretainedValue() as? [String: Any] else { continue }
            let percent = desc[kIOPSCurrentCapacityKey] as? Int
            let charging = desc[kIOPSIsChargingKey] as? Bool ?? false
            let state = desc[kIOPSPowerSourceStateKey] as? String ?? ""
            if percent != nil {
                let label: String
                if charging { label = "Charging" }
                else if state == kIOPSACPowerValue { label = "On AC" }
                else { label = "On Battery" }
                return (percent, charging, label)
            }
        }
        return (nil, false, "AC Power")
    }

    private func memoryUsedBytes() -> UInt64 {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let page = UInt64(vm_kernel_page_size)
        let usedPages = UInt64(stats.active_count + stats.wire_count + stats.compressor_page_count)
        return usedPages * page
    }

    private func localIPv4() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        var fallback: String?
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            if let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: current.pointee.ifa_name)
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                getnameinfo(addr, socklen_t(addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST)
                let ip = String(cString: hostname)
                let up = (flags & IFF_UP) != 0
                let loopback = (flags & IFF_LOOPBACK) != 0
                if up && !loopback && !ip.hasPrefix("169.254") {
                    if name == "en0" || name == "en1" { return ip }
                    if fallback == nil { fallback = ip }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return fallback
    }
}

func formatBytes(_ bytes: UInt64) -> String {
    let gb = Double(bytes) / 1_073_741_824
    if gb >= 1 { return String(format: "%.1f GB", gb) }
    let mb = Double(bytes) / 1_048_576
    return String(format: "%.0f MB", mb)
}
