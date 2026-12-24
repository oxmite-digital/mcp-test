# Storage Fix: iPhone Storage Assistant

Native SwiftUI app (iOS 17+). No login, backend or third-party AI. Requirements: `PRD.docx`.

```
brew install xcodegen && xcodegen generate && open StorageFix.xcodeproj
swift test --package-path Packages/StorageFixCore
```

- `Packages/StorageFixCore`: models, parsing, rules, guide content and calculations (no Apple UI frameworks).
- `StorageFix`: SwiftUI, PhotoKit, Vision, SwiftData.
- `StorageFixUITests`: launch and navigation smoke tests.
