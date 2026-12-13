import SwiftUI

struct RateChart: View {
    let history: [Traffic]

    var body: some View {
        HStack(spacing: 24) {
            meter("Download", "arrow.down", .blue, history.last?.received ?? 0)
            meter("Upload", "arrow.up", .purple, history.last?.sent ?? 0)
            Canvas { context, size in
                let peak = Double(history.map { max($0.received, $0.sent) }.max() ?? 0)
                for (key, color) in [(\Traffic.received, Color.blue), (\Traffic.sent, Color.purple)] {
                    var path = Path()
                    for (i, point) in history.enumerated() {
                        let x = size.width * Double(60 - history.count + i) / 59
                        let y = size.height * (1 - Double(point[keyPath: key]) / max(1, peak))
                        if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    context.stroke(path, with: .color(color), lineWidth: 1.6)
                }
            }
            .frame(height: 38)
            .accessibilityHidden(true)
            .help("Last 60 samples. Both lines use the same scale.")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func meter(_ title: String, _ icon: String, _ color: Color, _ bytes: Int64) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon).foregroundStyle(color).font(.callout.weight(.medium))
            Text(speed(bytes)).font(.title2.weight(.medium)).monospacedDigit()
        }
        .frame(minWidth: 118, alignment: .leading)
    }
}
