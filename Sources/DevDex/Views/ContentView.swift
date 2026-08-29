import SwiftUI

enum SidebarSelection: Hashable {
    case all
    case type(ProjectType)
    case bookmarks
    case envVault
}

struct ContentView: View {
    @EnvironmentObject var store: ProjectIndexStore
    @State private var selection: SidebarSelection? = .all

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection)
        } detail: {
            Group {
                if store.roots.isEmpty {
                    OnboardingView()
                } else if selection == .envVault {
                    EnvVaultView()
                } else {
                    ProjectBrowseView(selection: selection ?? .all)
                }
            }
        }
        .frame(minWidth: 920, minHeight: 620)
    }
}
