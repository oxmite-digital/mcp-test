import SwiftUI

struct OnboardingView: View {
    /// Called with true when the user chose to start a diagnosis.
    let finish: (Bool) -> Void
    @State private var page = 0

    private let pages: [(symbol: String, title: String, message: String, button: String)] = [
        ("internaldrive.fill", "Know your storage", "See what is filling your iPhone.", "Get started"),
        ("checklist", "Follow your fixing plan", "Clear storage guidance and quick cleanup.", "Continue"),
        ("lock.shield.fill", "Your data stays private",
         "Choose a settings screenshot only when you want a deeper diagnosis.", "Start diagnosis"),
    ]

    var body: some View {
        ActionScreen {
            HStack {
                if page > 0 {
                    Button("Back") { withAnimation { page -= 1 } }.frame(minWidth: 44, minHeight: 44)
                }
                Spacer()
                Button("Skip") { finish(false) }.frame(minWidth: 44, minHeight: 44)
            }
            HeroIllustration(symbol: pages[page].symbol)
                .id(page)
                .padding(.vertical, 24)
            Headline(title: pages[page].title, message: pages[page].message)
        } footer: {
            HStack(spacing: 6) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule().fill(index == page ? Theme.accent : Color.gray.opacity(0.3))
                        .frame(width: index == page ? 24 : 8, height: 8)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Page \(page + 1) of \(pages.count)")
            Button(pages[page].button) {
                if page < pages.count - 1 { withAnimation { page += 1 } } else { finish(true) }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }
}
