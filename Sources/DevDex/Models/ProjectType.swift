import SwiftUI

/// Every project type DevDex knows how to recognize from a marker file,
/// plus the fallback tiers (`.staticSite`, `.genericGit`, `.unknown`) used
/// when no language-specific manifest is present.
enum ProjectType: String, Codable, CaseIterable, Identifiable {
    case flutter
    case node
    case rust
    case go
    case python
    case swiftPackage
    case xcodeProject
    case javaGradle
    case javaMaven
    case ruby
    case php
    case staticSite
    case genericGit
    case unknown

    var id: String { rawValue }

    var label: String {
        switch self {
        case .flutter: return "Flutter"
        case .node: return "Node"
        case .rust: return "Rust"
        case .go: return "Go"
        case .python: return "Python"
        case .swiftPackage: return "Swift"
        case .xcodeProject: return "Xcode"
        case .javaGradle: return "Gradle"
        case .javaMaven: return "Maven"
        case .ruby: return "Ruby"
        case .php: return "PHP"
        case .staticSite: return "Static Site"
        case .genericGit: return "Git Repo"
        case .unknown: return "Unknown"
        }
    }

    var symbolName: String {
        switch self {
        case .flutter: return "bird"
        case .node: return "hexagon"
        case .rust: return "gearshape.2"
        case .go: return "arrow.forward.circle"
        case .python: return "chevron.left.forwardslash.chevron.right"
        case .swiftPackage: return "swift"
        case .xcodeProject: return "hammer"
        case .javaGradle: return "cup.and.saucer"
        case .javaMaven: return "shippingbox"
        case .ruby: return "diamond"
        case .php: return "server.rack"
        case .staticSite: return "doc.richtext"
        case .genericGit: return "arrow.triangle.branch"
        case .unknown: return "questionmark.folder"
        }
    }

    var tint: Color {
        switch self {
        case .flutter: return .blue
        case .node: return .green
        case .rust: return .orange
        case .go: return .cyan
        case .python: return .yellow
        case .swiftPackage: return .orange
        case .xcodeProject: return .indigo
        case .javaGradle, .javaMaven: return .red
        case .ruby: return .pink
        case .php: return .purple
        case .staticSite: return .teal
        case .genericGit: return .gray
        case .unknown: return .secondary
        }
    }

    /// Higher ranks first when a folder matches more than one marker.
    /// Language-specific manifests with unambiguous single-project semantics
    /// win over package.json, which is often incidental tooling config
    /// rather than the folder's real identity.
    var classificationRank: Int {
        switch self {
        case .xcodeProject: return 100
        case .swiftPackage: return 95
        case .flutter: return 90
        case .rust: return 90
        case .go: return 90
        case .python: return 80
        case .node: return 70
        case .javaGradle: return 65
        case .javaMaven: return 65
        case .ruby: return 60
        case .php: return 60
        case .genericGit: return 30
        case .staticSite: return 20
        case .unknown: return 0
        }
    }
}
