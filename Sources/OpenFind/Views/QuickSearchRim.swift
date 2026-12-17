import SwiftUI

/// Keep the glass and text stationary. Only the inset edge catches the light.
struct QuickSearchRim: View {
    let scale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    @State private var started = false

    var body: some View {
        let rim = RoundedRectangle(cornerRadius: 24 * scale, style: .continuous)
        if contrast == .increased || reduceTransparency {
            rim.strokeBorder(.primary.opacity(contrast == .increased ? 0.65 : 0.35), lineWidth: 1.5 * scale)
        } else {
            let spectrum = LinearGradient(
                colors: [.mint, .cyan, .blue, .indigo, .purple, .pink, .orange],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            rim.strokeBorder(spectrum, lineWidth: 1.25 * scale)
                .opacity(scheme == .dark ? 0.68 : 0.51)
                .overlay {
                    if !reduceMotion {
                        KeyframeAnimator(initialValue: 0.0, trigger: started) { phase in
                            if phase > 0, phase < 1 {
                                sweep(rim: rim, phase: phase)
                            }
                        } keyframes: { _ in
                            LinearKeyframe(1, duration: 2.8)
                        }
                        .onAppear { started = true }
                    }
                }
        }
    }

    private func sweep(rim: RoundedRectangle, phase: Double) -> some View {
        Canvas { context, size in
            // Travel by path length, not angle: the short sides and corners
            // stay at the same speed as the long edges as results expand.
            let path = rim.inset(by: scale).path(in: CGRect(origin: .zero, size: size))
            let distance = (phase + 0.5).truncatingRemainder(dividingBy: 1)
            let point = path.trimmedPath(from: 0, to: distance).currentPoint
                ?? CGPoint(x: size.width - scale, y: size.height / 2)
            context.opacity = min(1, phase * 9, (1 - phase) * 6)
            context.stroke(path, with: .radialGradient(
                Gradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: .cyan, location: 0.19),
                    .init(color: .blue, location: 0.39),
                    .init(color: .purple.opacity(0.92), location: 0.58),
                    .init(color: .pink.opacity(0.6), location: 0.76),
                    .init(color: .pink.opacity(0), location: 1)
                ]), center: point, startRadius: 0, endRadius: 112 * scale
            ), lineWidth: 2 * scale)
        }
    }
}
