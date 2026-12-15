import CSensors
import Darwin
import Foundation
import IOKit

/// One reading of everything the app shows. Fractions are 0...1; nil means unavailable.
struct Sample: Equatable {
    var cpu: Double = 0
    var cpuTemp: Double?  // °C
    var gpu: Double?
    var ram: Double = 0
}

final class Sampler {
    private var previousTicks: (busy: UInt64, total: UInt64)?

    func sample() -> Sample {
        Sample(cpu: cpuUsage(), cpuTemp: cpuTemperature(), gpu: gpuUsage(), ram: ramUsage())
    }

    // MARK: CPU

    /// Share of CPU time spent non-idle since the previous call.
    private func cpuUsage() -> Double {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        let user = UInt64(info.cpu_ticks.0)
        let system = UInt64(info.cpu_ticks.1)
        let idle = UInt64(info.cpu_ticks.2)
        let nice = UInt64(info.cpu_ticks.3)
        let busy = user + system + nice
        let total = busy + idle
        defer { previousTicks = (busy, total) }

        guard let previous = previousTicks, total > previous.total else { return 0 }
        return Double(busy - previous.busy) / Double(total - previous.total)
    }

    private func cpuTemperature() -> Double? {
        let value = SliverCPUTemperature()
        return value > 0 ? value : nil
    }

    // MARK: GPU

    /// "Device Utilization %" as reported by the graphics driver; the busiest GPU wins.
    private func gpuUsage() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS
        else { return nil }
        defer { IOObjectRelease(iterator) }

        var best: Double?
        var service = IOIteratorNext(iterator)
        while service != 0 {
            if let stats = IORegistryEntryCreateCFProperty(
                service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any],
                let percent = (stats["Device Utilization %"] as? NSNumber)?.doubleValue
            {
                best = max(best ?? 0, percent / 100)
            }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        return best
    }

    // MARK: RAM

    /// App memory + wired + compressed, the same sum Activity Monitor calls "Memory Used".
    private func ramUsage() -> Double {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        let app = Int64(stats.internal_page_count) - Int64(stats.purgeable_count)
        let pages = max(app, 0) + Int64(stats.wire_count) + Int64(stats.compressor_page_count)
        let used = Double(pages) * Double(vm_kernel_page_size)
        return min(used / Double(ProcessInfo.processInfo.physicalMemory), 1)
    }
}
