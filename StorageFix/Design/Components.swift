import SwiftUI

/// UI tests launch with "-stillMotion YES" so the screen can come to rest.
enum Motion {
    static var isStill: Bool { UserDefaults.standard.bool(forKey: "stillMotion") }
}

/// The one dominant action: gradient, glow, moving shine and spring press.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryLabel(configuration: configuration)
    }

    private struct PrimaryLabel: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
        private var reduceMotion: Bool { systemReduceMotion || Motion.isStill }
        @State private var shine = false

        var body: some View {
            configuration.label
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, minHeight: 70)
                .background {
                    ZStack {
                        if isEnabled {
                            // Darkened brand gradient keeps white text readable.
                            LinearGradient(colors: [Theme.accent, Color(hex: 0x0F766E)],
                                           startPoint: .leading, endPoint: .trailing)
                            if !reduceMotion {
                                GeometryReader { proxy in
                                    LinearGradient(colors: [.clear, .white.opacity(0.28), .clear],
                                                   startPoint: .leading, endPoint: .trailing)
                                        .frame(width: proxy.size.width * 0.4)
                                        .offset(x: shine ? proxy.size.width * 1.2 : -proxy.size.width * 0.6)
                                }
                            }
                        } else {
                            Color.gray
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                }
                .shadow(color: isEnabled ? Theme.teal.opacity(0.4) : .clear, radius: 14, y: 6)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: false)) { shine = true }
                }
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.teal.opacity(configuration.isPressed ? 0.25 : 0.12), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// Scrollable content with the main action pinned above the safe area.
struct ActionScreen<Content: View, Footer: View>: View {
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        ScrollView {
            VStack(spacing: 20) { content }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) { footer }
                // Keeps the pinned actions from covering the content at the largest text sizes.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.text)
    }
}

struct Card<Content: View>: View {
    var tint: Color = .white
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tint, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .shadow(color: .black.opacity(0.07), radius: 12, y: 4)
    }
}

/// Large layered symbol that floats gently; static with Reduce Motion.
struct HeroIllustration: View {
    let symbol: String
    var color: Color = Theme.teal
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || Motion.isStill }
    @State private var up = false
    @ScaledMetric private var size: CGFloat = 150

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.14))
            Circle().fill(color.opacity(0.14)).padding(size * 0.14)
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(LinearGradient(colors: [color, Theme.blue], startPoint: .top, endPoint: .bottom))
                .shadow(color: color.opacity(0.4), radius: 8, y: 6)
        }
        .frame(width: min(size, 220), height: min(size, 220))
        .offset(y: up ? -6 : 0)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2).repeatForever()) { up = true }
        }
        .accessibilityHidden(true)
    }
}

struct Headline: View {
    let title: String
    var message: String?

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message).font(.body).foregroundStyle(Theme.muted)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// Full-width tappable row used for choices and navigation.
struct ChoiceRow: View {
    let title: String
    let symbol: String
    var subtitle: String?
    var color: Color = Theme.teal
    var trailing: String = "chevron.right"

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(Theme.muted) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: trailing).foregroundStyle(Theme.muted).accessibilityHidden(true)
        }
        .foregroundStyle(Theme.text)
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
    }
}

struct CompletionBadge: View {
    var symbol = "checkmark.seal.fill"
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || Motion.isStill }
    @State private var shown = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 110))
            .foregroundStyle(Theme.gradient)
            .scaleEffect(shown || reduceMotion ? 1 : 0.3)
            .onAppear {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { shown = true }
            }
            .accessibilityHidden(true)
    }
}
