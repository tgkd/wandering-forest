import SwiftUI

struct CompactRate: View {
    let group: CompactList.Row

    var body: some View {
        let rate = group.rate
        HStack(spacing: 9) {
            Canvas { context, _ in
                for (index, bytes) in [rate.sent, rate.received].enumerated() {
                    let count = bytes == 0 ? 0 : min(8, 1 + Int(log10(Double(bytes))))
                    let color: Color = index == 0 ? .purple : .blue
                    for bar in 0..<8 {
                        let rect = CGRect(x: bar * 4, y: index * 9, width: 3, height: 7)
                        context.fill(Path(roundedRect: rect, cornerRadius: 1),
                                     with: .color(bar < count ? color : .secondary.opacity(0.16)))
                    }
                }
            }
            .frame(width: 31, height: 16)
            .accessibilityHidden(true)
            Text(rate.menuLabel).monospacedDigit().font(.caption)
                .frame(width: 126, alignment: .trailing)
        }
        .help("Sent \(speed(rate.sent)) · Received \(speed(rate.received))")
    }
}
