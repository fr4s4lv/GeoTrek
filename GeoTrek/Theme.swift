import SwiftUI

enum Theme {
    static let ink = Color(red: 0.055, green: 0.082, blue: 0.075)
    static let inkLift = Color(red: 0.090, green: 0.125, blue: 0.115)
    static let brass = Color(red: 0.79, green: 0.64, blue: 0.29)
    static let paper = Color(red: 0.94, green: 0.90, blue: 0.82)
    static let teal = Color(red: 0.16, green: 0.52, blue: 0.50)
    static let signal = Color(red: 0.85, green: 0.26, blue: 0.18)

    static var background: LinearGradient {
        LinearGradient(colors: [Theme.inkLift, Theme.ink], startPoint: .top, endPoint: .bottom)
    }
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}

/// Scheda con sfumatura diagonale in una tinta (verde-petrolio per «Dove sei?» e coordinate).
struct TintedCardStyle: ViewModifier {
    let tint: Color
    var strength: Double = 0.30

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(LinearGradient(colors: [tint.opacity(strength), tint.opacity(strength * 0.3)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [tint.opacity(0.55), tint.opacity(0.12)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing)))
    }
}

extension View {
    func tintedCard(_ tint: Color, strength: Double = 0.30) -> some View {
        modifier(TintedCardStyle(tint: tint, strength: strength))
    }
}
