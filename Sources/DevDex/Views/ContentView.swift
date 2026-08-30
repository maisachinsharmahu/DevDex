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
            HStack(spacing: 0) {
                Group {
                    if store.roots.isEmpty {
                        OnboardingView()
                    } else if selection == .envVault {
                        EnvVaultView()
                    } else {
                        ProjectBrowseView(selection: selection ?? .all)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let path = store.gitHistoryProjectPath, let project = store.records[path] {
                    Divider()
                    GitHistoryPanel(project: project) {
                        store.gitHistoryProjectPath = nil
                    }
                    .transition(.move(edge: .trailing))
                }
            }
            .animation(.easeInOut(duration: 0.18), value: store.gitHistoryProjectPath)
        }
        // The bare-minimum math (sidebar's 200pt floor + 3 cards at 260pt
        // + 2×14pt gaps + 32pt padding = 1040) turned out too tight in
        // practice: NavigationSplitView doesn't force the sidebar down to
        // its own minimum just because the window hits its floor, it can
        // sit at its 240pt *ideal* width instead, which was enough to
        // silently drop the grid back to 2 columns. Sized here against
        // sidebar-at-ideal (240) plus real margin, not the theoretical
        // best case.
        .frame(minWidth: 1160, minHeight: 620)
    }
}
