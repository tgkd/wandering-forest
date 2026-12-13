import AppKit

enum MenuBarMeter {
    static let size = NSSize(width: 88, height: 22)

    static func image(for traffic: Traffic?, colored: Bool) -> NSImage {
        NSImage(size: size, flipped: false) { _ in
            let dark = NSAppearance.currentDrawing().bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let upload = dark ? NSColor(red: 0.89, green: 0.61, blue: 1, alpha: 1)
                              : NSColor(red: 0.62, green: 0.14, blue: 0.74, alpha: 1)
            let download = dark ? NSColor(red: 0.42, green: 0.76, blue: 1, alpha: 1)
                                : NSColor(red: 0.04, green: 0.35, blue: 0.78, alpha: 1)
            draw(traffic?.sent, at: 11, color: colored ? upload : .labelColor)
            draw(traffic?.received, at: 0, color: colored ? download : .labelColor)
            return true
        }
    }

    private static func draw(_ bytes: Int64?, at y: CGFloat, color: NSColor) {
        let text = bytes.map { Traffic.short($0) + "/s" } ?? "—"
        let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        let label = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let width = label.size().width
        let origin = NSPoint(x: 54 - ceil(width), y: y - 1)
        label.draw(at: origin)

        let value = bytes ?? 0
        let filled = value > 0 ? min(7, max(1, Int(log10(Double(value))))) : 0
        for index in 0..<7 {
            let rect = NSRect(x: 60 + index * 4, y: Int(y) + 1, width: 3, height: 9)
            let fill = index < filled ? color : NSColor.labelColor.withAlphaComponent(0.19)
            fill.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
        }
    }
}
