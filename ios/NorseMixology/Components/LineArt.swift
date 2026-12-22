import SwiftUI
import NorseMixologyCore

/// A line drawing given as an SVG-style path, scaled to fit and centred.
/// `data` uses absolute M, L, C and Z commands only, every token separated by a space.
struct LineArt: Shape {
    let data: String
    let canvas: CGSize

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / canvas.width, rect.height / canvas.height)
        let x = rect.midX - canvas.width * scale / 2
        let y = rect.midY - canvas.height * scale / 2
        return Self.parse(data).applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: x, ty: y))
    }

    private static func parse(_ data: String) -> Path {
        var path = Path()
        var tokens = data.split(separator: " ").makeIterator()
        func number() -> CGFloat {
            guard let token = tokens.next(), let value = Double(token) else { return 0 }
            return CGFloat(value)
        }
        func point() -> CGPoint {
            let x = number()
            let y = number()
            return CGPoint(x: x, y: y)
        }
        while let command = tokens.next() {
            switch command {
            case "M":
                path.move(to: point())
            case "L":
                path.addLine(to: point())
            case "C":
                let control1 = point()
                let control2 = point()
                path.addCurve(to: point(), control1: control1, control2: control2)
            case "Z":
                path.closeSubpath()
            default:
                assertionFailure("Unknown path command \(command)")
            }
        }
        return path
    }
}

/// The rune ᛉ, the app's mark: a stem with two raised arms.
struct RuneMark: View {
    var color: Color = DesignTokens.accent
    var lineWidth: CGFloat = 2

    var body: some View {
        LineArt(data: "M 60 30 L 60 92 M 60 62 L 34 32 M 60 62 L 86 32", canvas: CGSize(width: 120, height: 120))
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .square))
            .accessibilityHidden(true)
    }
}

/// A recipe's glass with the drink in it, in line and one flat colour.
struct GlassArt: View {
    let glass: GlassType
    let tint: DrinkTint
    var lineColor: Color = DesignTokens.accent
    var lineWidth: CGFloat = 1.4

    private static let canvas = CGSize(width: 34, height: 34)

    var body: some View {
        ZStack {
            LineArt(data: glass.liquidPath, canvas: Self.canvas)
                .fill(Color(hex: tint.liquid).opacity(tint == .clear ? 0.45 : 1))
            LineArt(data: glass.outlinePath, canvas: Self.canvas)
                .stroke(lineColor, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private extension GlassType {
    /// Drawn on a 34 × 34 grid.
    var outlinePath: String {
        switch self {
        case .coupe: return "M 8 6 L 26 6 C 26 16 22 20 17 20 C 12 20 8 16 8 6 Z M 17 20 L 17 29 M 12 29 L 22 29"
        case .rocks: return "M 7 10 L 27 10 L 25 28 L 9 28 L 7 10 Z"
        case .highball: return "M 11 4 L 23 4 L 23 30 L 11 30 L 11 4 Z"
        case .martini: return "M 6 8 L 28 8 L 17 19 L 6 8 Z M 17 19 L 17 29 M 12 29 L 22 29"
        case .collins: return "M 12 3 L 22 3 L 22 31 L 12 31 L 12 3 Z"
        case .hurricane: return "M 10 4 L 24 4 C 24 10 21 12 21 15 C 21 18 24 20 24 23 C 24 26 21 27 17 27 C 13 27 10 26 10 23 C 10 20 13 18 13 15 C 13 12 10 10 10 4 Z M 17 27 L 17 30 M 12 30 L 22 30"
        case .flute: return "M 13 3 L 21 3 C 21 11 21 20 17 20 C 13 20 13 11 13 3 Z M 17 20 L 17 29 M 12 29 L 22 29"
        case .mug: return "M 8 8 L 23 8 L 23 28 L 8 28 L 8 8 Z M 23 12 L 25.5 12 C 26.88 12 28 13.12 28 14.5 L 28 19.5 C 28 20.88 26.88 22 25.5 22 L 23 22"
        case .wineGlass: return "M 10 4 L 24 4 C 25 13 22 18 17 18 C 12 18 9 13 10 4 Z M 17 18 L 17 29 M 12 29 L 22 29"
        }
    }

    var liquidPath: String {
        switch self {
        case .coupe: return "M 9.3 10 L 24.7 10 C 23.8 16 21 18.4 17 18.4 C 13 18.4 10.2 16 9.3 10 Z"
        case .rocks: return "M 8.8 16 L 25.2 16 L 24 26.8 L 10 26.8 L 8.8 16 Z"
        case .highball: return "M 12.2 11 L 21.8 11 L 21.8 28.8 L 12.2 28.8 L 12.2 11 Z"
        case .martini: return "M 10.2 11 L 23.8 11 L 17 17.8 L 10.2 11 Z"
        case .collins: return "M 13.2 10 L 20.8 10 L 20.8 29.8 L 13.2 29.8 L 13.2 10 Z"
        case .hurricane: return "M 12 9 L 22 9 C 21.4 11.2 19.8 12.8 19.8 15 C 19.8 18.4 22.8 20.4 22.8 23 C 22.8 25.2 20.4 25.8 17 25.8 C 13.6 25.8 11.2 25.2 11.2 23 C 11.2 20.4 14.2 18.4 14.2 15 C 14.2 12.8 12.6 11.2 12 9 Z"
        case .flute: return "M 14.2 8 L 19.8 8 C 19.7 14.5 19 18.8 17 18.8 C 15 18.8 14.3 14.5 14.2 8 Z"
        case .mug: return "M 9.2 13 L 21.8 13 L 21.8 26.8 L 9.2 26.8 L 9.2 13 Z"
        case .wineGlass: return "M 11 9.5 L 23 9.5 C 22.6 14.3 20.5 16.8 17 16.8 C 13.5 16.8 11.4 14.3 11 9.5 Z"
        }
    }
}

/// The outline on a shelf tile: a bottle, can, fruit or herb.
struct ShelfArtView: View {
    let art: ShelfArt
    var lineWidth: CGFloat = 1.6

    var body: some View {
        LineArt(data: art.path, canvas: art.canvas)
            .stroke(DesignTokens.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }
}

private extension ShelfArt {
    var canvas: CGSize {
        switch self {
        case .tallBottle: return CGSize(width: 22, height: 44)
        case .squareBottle: return CGSize(width: 26, height: 44)
        case .roundBottle: return CGSize(width: 26, height: 44)
        case .wineBottle: return CGSize(width: 18, height: 44)
        case .can: return CGSize(width: 24, height: 36)
        case .carton: return CGSize(width: 24, height: 40)
        case .jar: return CGSize(width: 26, height: 34)
        case .dropper: return CGSize(width: 20, height: 44)
        case .citrus: return CGSize(width: 34, height: 34)
        case .berry: return CGSize(width: 32, height: 34)
        case .tropical: return CGSize(width: 26, height: 40)
        case .herb: return CGSize(width: 30, height: 36)
        case .peel: return CGSize(width: 34, height: 30)
        case .olive: return CGSize(width: 32, height: 34)
        case .spice: return CGSize(width: 30, height: 30)
        }
    }

    var path: String {
        switch self {
        case .tallBottle: return "M 8 2 L 14 2 L 14 10 C 18 12 20 15 20 19 L 20 40 C 20 41.1 19.1 42 18 42 L 4 42 C 2.9 42 2 41.1 2 40 L 2 19 C 2 15 4 12 8 10 L 8 2 Z"
        case .squareBottle: return "M 9 2 L 17 2 L 17 8 L 20 8 C 21.66 8 23 9.34 23 11 L 23 40 C 23 41.1 22.1 42 21 42 L 5 42 C 3.9 42 3 41.1 3 40 L 3 11 C 3 9.34 4.34 8 6 8 L 9 8 L 9 2 Z"
        case .roundBottle: return "M 10.5 2 L 15.5 2 L 15.5 12 C 20.5 13.5 23 18 23 24 L 23 40 C 23 41.1 22.1 42 21 42 L 5 42 C 3.9 42 3 41.1 3 40 L 3 24 C 3 18 5.5 13.5 10.5 12 L 10.5 2 Z"
        case .wineBottle: return "M 7 2 L 11 2 L 11 14 C 15 16 16 18 16 21 L 16 40 C 16 41.1 15.1 42 14 42 L 4 42 C 2.9 42 2 41.1 2 40 L 2 21 C 2 18 3 16 7 14 L 7 2 Z"
        case .can: return "M 5 3 L 19 3 L 21 6 L 21 31 L 19 34 L 5 34 L 3 31 L 3 6 L 5 3 Z M 3 10 L 21 10 M 3 27 L 21 27"
        case .carton: return "M 5 12 L 8 4 L 16 4 L 19 12 L 19 38 L 5 38 L 5 12 Z M 5 12 L 19 12"
        case .jar: return "M 7 2 L 19 2 L 19 7 L 7 7 L 7 2 Z M 5 7 L 21 7 C 22.1 7 23 7.9 23 9 L 23 30 C 23 31.1 22.1 32 21 32 L 5 32 C 3.9 32 3 31.1 3 30 L 3 9 C 3 7.9 3.9 7 5 7 Z"
        case .dropper: return "M 8 2 L 12 2 L 12 10 L 8 10 L 8 2 Z M 6 10 L 14 10 L 14 16 C 17 17 18 19 18 22 L 18 40 C 18 41.1 17.1 42 16 42 L 4 42 C 2.9 42 2 41.1 2 40 L 2 22 C 2 19 3 17 6 16 L 6 10 Z"
        case .citrus: return "M 3 17 C 3 24.73 9.27 31 17 31 C 24.73 31 31 24.73 31 17 C 31 9.27 24.73 3 17 3 C 9.27 3 3 9.27 3 17 Z M 17 7 L 17 27 M 7 17 L 27 17 M 10 10 L 24 24 M 24 10 L 10 24"
        case .berry: return "M 3 22 C 3 25.87 6.13 29 10 29 C 13.87 29 17 25.87 17 22 C 17 18.13 13.87 15 10 15 C 6.13 15 3 18.13 3 22 Z M 15 22 C 15 25.87 18.13 29 22 29 C 25.87 29 29 25.87 29 22 C 29 18.13 25.87 15 22 15 C 18.13 15 15 18.13 15 22 Z M 10 15 C 12 8 16 5 16 2 M 22 15 C 20 8 16 5 16 2"
        case .tropical: return "M 4 27 C 4 33.08 8.03 38 13 38 C 17.97 38 22 33.08 22 27 C 22 20.92 17.97 16 13 16 C 8.03 16 4 20.92 4 27 Z M 13 16 L 13 4 M 13 12 L 7 5 M 13 12 L 19 5 M 8 22 L 18 32 M 18 22 L 8 32"
        case .herb: return "M 15 34 L 15 14 M 15 14 C 6 14 3 6 4 2 C 10 2 15 6 15 14 Z M 15 20 C 23 20 26 13 26 9 C 20 9 15 12 15 20 Z"
        case .peel: return "M 3 20 C 9 6 25 6 31 20 C 25 14 9 14 3 20 Z"
        case .olive: return "M 5.5 21 C 5.5 25.97 8.86 30 13 30 C 17.14 30 20.5 25.97 20.5 21 C 20.5 16.03 17.14 12 13 12 C 8.86 12 5.5 16.03 5.5 21 Z M 11 17 C 11 18.1 11.9 19 13 19 C 14.1 19 15 18.1 15 17 C 15 15.9 14.1 15 13 15 C 11.9 15 11 15.9 11 17 Z M 18 13 L 28 2"
        case .spice: return "M 15 3 L 18 11 L 26 12 L 20 18 L 22 26 L 15 22 L 8 26 L 10 18 L 4 12 L 12 11 L 15 3 Z"
        }
    }
}
