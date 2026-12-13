import SwiftUI

struct TrafficSummary: View {
    let monitor: Monitor

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                total("Sent", symbol: "arrow.up", color: .purple, bytes: monitor.session.sent)
                total("Received", symbol: "arrow.down", color: .blue, bytes: monitor.session.received)
            }
            let history = monitor.history
            Canvas { context, size in
                let peak = Double(max(1, history.map { max($0.received, $0.sent) }.max() ?? 0))
                let step = size.width / 60
                let half = size.height / 2
                for index in 0..<60 {
                    let x = CGFloat(index) * step + 1
                    let width = step - 2
                    let track = CGRect(x: x, y: 0, width: width, height: size.height)
                    context.fill(Path(roundedRect: track, cornerRadius: width / 2), with: .color(.secondary.opacity(0.10)))
                    let offset = index + history.count - 60
                    guard offset >= 0 else { continue }
                    let point = history[offset]
                    for (amount, up) in [(point.sent, true), (point.received, false)] where amount > 0 {
                        let height = max(2, (half - 1) * Double(amount) / peak)
                        let bar = CGRect(x: x, y: up ? half - height - 1 : half + 1, width: width, height: height)
                        context.fill(Path(roundedRect: bar, cornerRadius: 2), with: .color(up ? .purple : .blue))
                    }
                }
            }
            .frame(height: 72)
            .accessibilityHidden(true)
            HStack {
                Text("Last 60 samples")
                Spacer()
                Text(monitor.current.menuLabel + "/s").monospacedDigit()
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
    }

    private func total(_ title: String, symbol: String, color: Color, bytes: Int64) -> some View {
        HStack(spacing: 4) {
            Label(title, systemImage: symbol).foregroundStyle(color)
            Spacer(minLength: 2)
            Text(bytes == 0 ? "0 B" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .decimal))
                .monospacedDigit()
        }
        .font(.callout.weight(.medium))
        .padding(.vertical, 6).padding(.horizontal, 9)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .help("Observed since launch across all sampled connections")
    }
}
