import AppKit
import CSensors
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let interval: TimeInterval = 2

    private let sampler = Sampler()
    private lazy var model = PanelModel()
    private var isPopoverLoaded = false
    /// Built on first click so the idle app never loads SwiftUI.
    private lazy var popover: NSPopover = {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .vibrantDark)
        popover.contentViewController = NSHostingController(rootView: PanelView(model: model))
        isPopoverLoaded = true
        return popover
    }()
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var lastDrawn: (metrics: [Metric], dark: Bool)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover)

        tick()
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        let metrics = Metric.all(from: sampler.sample())
        if isPopoverLoaded, popover.isShown { model.metrics = metrics }

        guard let button = statusItem.button else { return }
        let dark = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        // Skip the redraw when nothing visible changed.
        let visible = metrics.map(quantized)
        if let last = lastDrawn, last.metrics == visible, last.dark == dark { return }
        lastDrawn = (visible, dark)
        button.image = StatusImage.render(visible, dark: dark)
    }

    /// Rounds the fill to what the 14 pt bar can actually show at 2x.
    private func quantized(_ metric: Metric) -> Metric {
        Metric(id: metric.id, label: metric.label, fill: (metric.fill * 28).rounded() / 28,
               level: metric.level, detail: "")
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            model.metrics = Metric.all(from: sampler.sample())
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}

// MARK: Entry point

let arguments = CommandLine.arguments

if arguments.contains("--dump") {
    // Print one set of readings and exit. CPU usage needs two samples to form a delta.
    let sampler = Sampler()
    _ = sampler.sample()
    Thread.sleep(forTimeInterval: 1)
    let sample = sampler.sample()
    print("Temperature sensors:")
    SliverDumpTemperatures()
    print("Sample: \(sample)")
    for metric in Metric.all(from: sample) {
        print("  \(metric.label)  fill=\(String(format: "%.2f", metric.fill))  \(metric.level)  \(metric.detail)")
    }
    exit(0)
}

if let index = arguments.firstIndex(of: "--render"), arguments.count > index + 1 {
    // Write preview PNGs of the menu bar item: live readings, and a fixed set showing all colours.
    let directory = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
    let sampler = Sampler()
    _ = sampler.sample()
    Thread.sleep(forTimeInterval: 1)
    let live = Metric.all(from: sampler.sample())
    let demo = Metric.all(from: Sample(cpu: 0.35, cpuTemp: 97, gpu: 0.15, ram: 0.82))
    do {
        try StatusImage.writePreview(live, dark: true, to: directory.appendingPathComponent("live-dark.png"))
        try StatusImage.writePreview(demo, dark: true, to: directory.appendingPathComponent("demo-dark.png"))
        try StatusImage.writePreview(demo, dark: false, to: directory.appendingPathComponent("demo-light.png"))

        if #available(macOS 14, *) {
            try MainActor.assumeIsolated {
                try renderPanel(demo, to: directory.appendingPathComponent("panel-dark.png"))
            }
        }
    } catch {
        print("render failed: \(error)")
        exit(1)
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
