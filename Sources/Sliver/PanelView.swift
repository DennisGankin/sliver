import ServiceManagement
import SwiftUI

final class PanelModel: ObservableObject {
    @Published var metrics: [Metric] = Metric.all(from: Sample())
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Sliver: could not change launch at login: \(error.localizedDescription)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

/// The dropdown: the same four bars, wider, with the exact reading on the right.
struct PanelView: View {
    @ObservedObject var model: PanelModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                ForEach(model.metrics) { metric in
                    HStack(spacing: 12) {
                        Text(metric.label)
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 36, alignment: .leading)
                        BarView(fill: metric.fill, level: metric.level)
                        Text(metric.detail)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(width: 34, alignment: .trailing)
                    }
                }
            }
            .padding(.vertical, 14)

            Divider().overlay(.white.opacity(0.12))

            HStack {
                Toggle("Launch at login", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }))
                    .toggleStyle(.checkbox)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
            }
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.65))
            .padding(.vertical, 10)
        }
        .padding(.horizontal, 16)
        .frame(width: 270)
        .foregroundStyle(.white)
    }
}

private struct BarView: View {
    let fill: Double
    let level: Level

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.2))
                Rectangle()
                    .fill(Color(nsColor: StatusImage.color(for: level, dark: true)))
                    .frame(width: fill > 0 ? max(geometry.size.width * fill, 2) : 0)
                    .animation(.easeOut(duration: 0.4), value: fill)
            }
        }
        .frame(height: 7)
        .clipShape(RoundedRectangle(cornerRadius: 1.5))
    }
}
