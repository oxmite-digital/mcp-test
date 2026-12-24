import StorageFixCore
import SwiftUI

struct FixesView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""

    var body: some View {
        let articles = model.library.search(query)
        List {
            if query.isEmpty {
                Section("Fixes") {
                    NavigationLink { SystemDataView() } label: { Label("System Data", systemImage: "gearshape.2.fill") }
                    NavigationLink { WhatsAppView() } label: { Label("WhatsApp", systemImage: "message.fill") }
                    NavigationLink { BackupView() } label: { Label("iCloud & Backup", systemImage: "icloud.fill") }
                    NavigationLink { AppStorageView() } label: { Label("App storage", systemImage: "square.grid.2x2.fill") }
                    NavigationLink { QuickCleanView() } label: { Label("Quick Clean", systemImage: "sparkles") }
                }
            }
            ForEach(categories(articles), id: \.self) { category in
                Section(query.isEmpty ? "Help: \(category)" : category) {
                    ForEach(articles.filter { $0.category == category }) { article in
                        NavigationLink(article.question) { ArticleView(article: article) }
                    }
                }
            }
            if articles.isEmpty { Text("No help articles match. Try another word.") }
        }
        .frame(maxWidth: .infinity)
        .navigationTitle("Fixes")
        .searchable(text: $query, prompt: "Search help")
        .toolbar {
            NavigationLink { SettingsView() } label: { Image(systemName: "gearshape.fill") }
                .accessibilityLabel("Settings")
        }
    }

    private func categories(_ articles: [HelpArticle]) -> [String] {
        articles.reduce(into: []) { if !$0.contains($1.category) { $0.append($1.category) } }
    }
}

struct ArticleView: View {
    let article: HelpArticle
    @Environment(AppModel.self) private var model

    var body: some View {
        ActionScreen {
            HeroIllustration(symbol: "lightbulb.fill", color: Theme.blue)
            Headline(title: article.question, message: article.answer)
        } footer: {
            if let guide = article.guideID.flatMap(model.library.guide) {
                NavigationLink("Start guide") { GuideView(guide: guide) }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GuideLink: View {
    let id: String
    @Environment(AppModel.self) private var model

    var body: some View {
        if let guide = model.library.guide(id) {
            NavigationLink { GuideView(guide: guide) } label: {
                ChoiceRow(title: guide.title, symbol: guide.steps.first?.symbol ?? "book", subtitle: guide.summary)
            }
        }
    }
}

struct AppStorageView: View {
    var body: some View {
        ActionScreen {
            Headline(title: "App storage", message: "Choose a kind of app.")
            ForEach(["installed-apps", "streaming", "social", "safari", "messages-files", "general-low-space"], id: \.self) {
                GuideLink(id: $0)
            }
        } footer: {
            EmptyView()
        }
        .navigationTitle("App storage")
        .navigationBarTitleDisplayMode(.inline)
    }
}
