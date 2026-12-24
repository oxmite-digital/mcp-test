import Foundation

public struct GuideStep: Codable, Sendable, Equatable {
    public var title: String
    public var instruction: String
    public var symbol: String
    /// Menu path shown as a labelled illustration, e.g. ["Settings", "General"].
    public var path: [String]
}

public struct Guide: Codable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var summary: String
    public var topic: String
    public var appVersions: String
    public var warning: String?
    public var fallback: String
    public var sourceURL: String
    public var reviewed: String
    public var steps: [GuideStep]
}

public struct HelpArticle: Codable, Sendable, Identifiable {
    public var id: String
    public var category: String
    public var question: String
    public var answer: String
    public var guideID: String?
}

public struct ContentLibrary: Sendable {
    struct GuideFile: Codable { var version: Int; var guides: [Guide] }
    struct HelpFile: Codable { var version: Int; var articles: [HelpArticle] }

    public let version: Int
    public let guides: [Guide]
    public let articles: [HelpArticle]

    public static func bundled() throws -> ContentLibrary {
        let guides: GuideFile = try Resource.load("guides")
        let help: HelpFile = try Resource.load("help")
        return ContentLibrary(version: guides.version, guides: guides.guides, articles: help.articles)
    }

    public static let empty = ContentLibrary(version: 0, guides: [], articles: [])

    public func guide(_ id: String) -> Guide? { guides.first { $0.id == id } }
    public func guides(topic: String) -> [Guide] { guides.filter { $0.topic == topic } }

    public func search(_ query: String) -> [HelpArticle] {
        let words = query.lowercased().split(separator: " ")
        guard !words.isEmpty else { return articles }
        return articles.filter { article in
            let text = "\(article.question) \(article.answer) \(article.category)".lowercased()
            return words.allSatisfy { text.contains($0) }
        }
    }
}
