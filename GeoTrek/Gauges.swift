import SwiftUI

/// Tacche lungo un arco. Gli angoli sono in gradi: 0 = in alto, positivi in senso orario.
struct ArcTicks: Shape {
    var startAngle: Double
    var endAngle: Double
    var count: Int
    var length: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard count > 0 else { return p }
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0...count {
            let a = (startAngle + (endAngle - startAngle) * Double(i) / Double(count)) * .pi / 180
            let dx = CGFloat(sin(a))
            let dy = -CGFloat(cos(a))
            p.move(to: CGPoint(x: c.x + dx * r, y: c.y + dy * r))
            p.addLine(to: CGPoint(x: c.x + dx * r * (1 - length), y: c.y + dy * r * (1 - length)))
        }
        return p
    }
}

/// Indicatore ad anello moderno (270°).
struct ArcGauge: View {
    var fraction: Double
    var valueText: String
    var unit: String
    var colors: [Color]

    var body: some View {
        SquareReader { s in
            let r = s / 2
            let w = r * 0.17
            let f = min(max(fraction, 0.0005), 1)
            ZStack {
                Circle().trim(from: 0, to: 0.75)
                    .rotation(.degrees(135))
                    .stroke(Color.white.opacity(0.1), style: StrokeStyle(lineWidth: w, lineCap: .round))
                    .padding(w / 2)
                Circle().trim(from: 0, to: 0.75 * f)
                    .rotation(.degrees(135))
                    .stroke(AngularGradient(colors: colors, center: .center, startAngle: .degrees(135), endAngle: .degrees(405)),
                            style: StrokeStyle(lineWidth: w, lineCap: .round))
                    .padding(w / 2)
                VStack(spacing: 0) {
                    Text(valueText)
                        .font(.system(size: r * 0.42, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text(unit)
                        .font(.system(size: r * 0.14, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, r * 0.3)
            }
            .animation(.easeOut(duration: 0.35), value: fraction)
        }
    }
}

/// Display "a cristalli liquidi" ambra su nero.
struct LCDReadout: View {
    var text: String
    var unit: String
    var size: CGFloat = 56
    var color = Color(red: 1.0, green: 0.72, blue: 0.2)

    var body: some View {
        VStack(spacing: 2) {
            Text(text)
                .font(.system(size: size, weight: .medium, design: .monospaced))
                .foregroundStyle(color)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(unit)
                .font(.system(size: size * 0.3, weight: .medium, design: .monospaced))
                .foregroundStyle(color.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(white: 0.3), lineWidth: 3))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.black, lineWidth: 1).padding(3))
    }
}
