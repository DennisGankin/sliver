import AppKit

/// Draws the menu bar item: "CPU ▮ CPU° ▮ GPU ▮ RAM ▮" with thin vertical bars.
enum StatusImage {
    static let height: CGFloat = 18
    private static let barSize = CGSize(width: 7, height: 14)
    private static let cornerRadius: CGFloat = 1.5
    private static let labelGap: CGFloat = 4
    private static let itemGap: CGFloat = 9
    private static let font = NSFont.systemFont(ofSize: 11, weight: .medium)

    static func render(_ metrics: [Metric], dark: Bool) -> NSImage {
        let base: NSColor = dark ? .white : .black
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: base]
        let labels = metrics.map { NSAttributedString(string: $0.label, attributes: attributes) }

        var width: CGFloat = 0
        for label in labels {
            width += ceil(label.size().width) + labelGap + barSize.width
        }
        width += itemGap * CGFloat(max(metrics.count - 1, 0))

        let image = NSImage(size: NSSize(width: ceil(width), height: height), flipped: false) { _ in
            var x: CGFloat = 0
            for (metric, label) in zip(metrics, labels) {
                let labelSize = label.size()
                label.draw(at: NSPoint(x: x, y: ((height - labelSize.height) / 2).rounded()))
                x += ceil(labelSize.width) + labelGap

                let track = NSRect(x: x, y: (height - barSize.height) / 2,
                                   width: barSize.width, height: barSize.height)
                let radius = cornerRadius
                let trackPath = NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius)
                base.withAlphaComponent(0.25).setFill()
                trackPath.fill()

                if metric.fill > 0 {
                    NSGraphicsContext.saveGraphicsState()
                    trackPath.addClip()
                    var fill = track
                    fill.size.height = max(barSize.height * metric.fill, 1.5)
                    color(for: metric.level, dark: dark).setFill()
                    fill.fill()
                    NSGraphicsContext.restoreGraphicsState()
                }
                x += barSize.width + itemGap
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    static func color(for level: Level, dark: Bool) -> NSColor {
        switch level {
        case .normal: return dark ? .white : .black
        case .warning:
            // Pure yellow disappears on a light menu bar, so use amber there.
            return dark ? NSColor(srgbRed: 1.0, green: 0.84, blue: 0.04, alpha: 1)
                        : NSColor(srgbRed: 0.80, green: 0.52, blue: 0.0, alpha: 1)
        case .critical:
            return dark ? NSColor(srgbRed: 1.0, green: 0.27, blue: 0.23, alpha: 1)
                        : NSColor(srgbRed: 0.84, green: 0.10, blue: 0.10, alpha: 1)
        }
    }

    /// Writes an enlarged preview on a menu-bar-like background (used by `--render`).
    static func writePreview(_ metrics: [Metric], dark: Bool, to url: URL) throws {
        let image = render(metrics, dark: dark)
        let scale: CGFloat = 4
        let padding: CGFloat = 8
        let size = NSSize(width: image.size.width + padding * 2, height: image.size.height + padding)
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        (dark ? NSColor(white: 0.11, alpha: 1) : NSColor(white: 0.92, alpha: 1)).setFill()
        NSRect(origin: .zero, size: size).fill()
        image.draw(in: NSRect(x: padding, y: padding / 2, width: image.size.width, height: image.size.height))
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using: .png, properties: [:])!.write(to: url)
    }
}
