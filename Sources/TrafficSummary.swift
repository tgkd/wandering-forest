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
                var tracks = Path()
                var uploads = Path()
                var downloads = Path()
                for index in 0..<60 {
                    let x = CGFloat(index) * step + 1
                    let width = step - 2
                    let track = CGRect(x: x, y: 0, width: width, height: size.height)
                    tracks.addRoundedRect(in: track, cornerSize: CGSize(width: width / 2, height: width / 2))
                    let offset = index + history.count - 60
                    guard offset >= 0 else { continue }
                    let point = history[offset]
                    for (amount, up) in [(point.sent, true), (point.received, false)] where amount > 0 {
                        let height = max(2, (half - 1) * Double(amount) / peak)
                        let bar = CGRect(x: x, y: up ? half - height - 1 : half + 1, width: width, height: height)
                        let radius = CGSize(width: 1.5, height: 1.5)
                        if up { uploads.addRoundedRect(in: bar, cornerSize: radius) }
                        else { downloads.addRoundedRect(in: bar, cornerSize: radius) }
                    }
                }
                context.fill(tracks, with: .color(.secondary.opacity(0.10)))
                context.fill(uploads, with: .color(.purple))
                context.fill(downloads, with: .color(.blue))
            }
            .frame(height: 72)
            .accessibilityHidden(true)
            HStack {
                Text("Last 60 samples")
                Spacer()
                Text("↑ " + speed(monitor.current.sent)).frame(width: 94, alignment: .trailing)
                Text("↓ " + speed(monitor.current.received)).frame(width: 94, alignment: .trailing)
            }
            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            .frame(height: 15)
        }
        .padding(14)
    }

    private func total(_ title: String, symbol: String, color: Color, bytes: Int64) -> some View {
        HStack(spacing: 4) {
            Label(title, systemImage: symbol).foregroundStyle(color)
            Spacer(minLength: 2)
            Text(bytes == 0 ? "0 B" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .decimal))
                .monospacedDigit().minimumScaleFactor(0.75)
        }
        .font(.callout.weight(.medium))
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .help("Observed since launch across all sampled connections")
    }
}
