import Foundation

#if DEBUG
enum MemoryMonitor {
    static func logMemoryUsage(tag: String = "") {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4

        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }

        guard result == KERN_SUCCESS else { return }

        let usedMB = Double(info.resident_size) / 1024 / 1024
        print("🧠 [Memory\(tag.isEmpty ? "" : " \(tag)")] \(String(format: "%.1f", usedMB)) MB")
    }

    static func startMonitoring(interval: TimeInterval = 30) {
        Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            logMemoryUsage(tag: "Periodic")
        }
    }
}
#endif
