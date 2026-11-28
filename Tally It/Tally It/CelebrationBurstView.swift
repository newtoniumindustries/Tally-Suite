import SwiftUI

/// Lightweight pure-SwiftUI confetti burst shown briefly when a team wins or a match finishes.
/// Automatically skips animation when Reduce Motion is enabled.
struct CelebrationBurstView: View {
    let trigger: Int
    let tintColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false
    @State private var lastHandledTrigger = 0

    private let particleCount = 26

    var body: some View {
        GeometryReader { proxy in
            if isAnimating && !reduceMotion {
                ZStack {
                    ForEach(0..<particleCount, id: \.self) { index in
                        let angle = (Double(index) / Double(particleCount)) * 2.0 * .pi
                        let distance = CGFloat(65 + (index % 5) * 28)
                        let dx = cos(angle) * distance
                        let dy = sin(angle) * distance - 40
                        let colors: [Color] = [tintColor, .yellow, .green, .orange, .pink, .cyan]
                        let size = CGFloat(6 + (index % 4) * 2)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(colors[index % colors.count])
                            .frame(width: size, height: size * 1.4)
                            .rotationEffect(.degrees(isAnimating ? Double(index * 45) : 0))
                            .position(
                                x: proxy.size.width / 2 + (isAnimating ? dx : 0),
                                y: proxy.size.height * 0.28 + (isAnimating ? dy : 0)
                            )
                            .opacity(isAnimating ? 0.0 : 1.0)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, newValue in
            guard newValue > lastHandledTrigger, !reduceMotion else { return }
            lastHandledTrigger = newValue
            isAnimating = false
            withAnimation(.easeOut(duration: 1.15)) {
                isAnimating = true
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1200))
                if lastHandledTrigger == newValue {
                    isAnimating = false
                }
            }
        }
    }
}
