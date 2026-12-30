ClaudeLimits is a macOS 14+ SwiftUI menu bar app, forked from eddmann/ClaudeMeter; keep UI state on `@MainActor @Observable` types and non-UI work in actor services/repositories.

Build with `xcodebuild clean build -project ClaudeLimits.xcodeproj -scheme ClaudeLimits -configuration Debug`; test with `xcodebuild test -project ClaudeLimits.xcodeproj -scheme ClaudeLimits -configuration Debug`.

New `AppSettings` keys must persist through `SettingsRepository`, appear in `SettingsView` when user-facing, and decode old saved settings safely.
