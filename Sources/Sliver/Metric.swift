import Foundation

enum Level {
    case normal, warning, critical
}

/// A bar as shown in the menu bar and the dropdown.
struct Metric: Identifiable, Equatable {
    let id: String
    let label: String
    /// Fill of the bar, 0...1.
    let fill: Double
    let level: Level
    /// Exact reading, shown only in the dropdown.
    let detail: String

    /// The four bars, in display order: CPU, CPU°, GPU, RAM.
    static func all(from sample: Sample) -> [Metric] {
        [
            usage("CPU", sample.cpu),
            temperature("CPU°", sample.cpuTemp),
            usage("GPU", sample.gpu),
            usage("RAM", sample.ram),
        ]
    }

    private static func usage(_ label: String, _ value: Double?) -> Metric {
        guard let value else {
            return Metric(id: label, label: label, fill: 0, level: .normal, detail: "–")
        }
        let clamped = min(max(value, 0), 1)
        let level: Level = clamped >= 0.90 ? .critical : clamped >= 0.75 ? .warning : .normal
        return Metric(id: label, label: label, fill: clamped, level: level,
                      detail: "\(Int((clamped * 100).rounded()))%")
    }

    /// The bar spans 30...100 °C; yellow from 80 °C, red from 95 °C.
    private static func temperature(_ label: String, _ celsius: Double?) -> Metric {
        guard let celsius else {
            return Metric(id: label, label: label, fill: 0, level: .normal, detail: "–")
        }
        let fill = min(max((celsius - 30) / 70, 0), 1)
        let level: Level = celsius >= 95 ? .critical : celsius >= 80 ? .warning : .normal
        return Metric(id: label, label: label, fill: fill, level: level,
                      detail: "\(Int(celsius.rounded()))°")
    }
}
