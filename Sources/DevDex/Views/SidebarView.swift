import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var store: ProjectIndexStore
    @EnvironmentObject var coordinator: ScanCoordinator
    @Binding var selection: SidebarSelection?
    @State private var showingSettings = false

    private var typeCounts: [(ProjectType, Int)] {
        let counts = Dictionary(grouping: store.allRecords, by: { $0.primaryType }).mapValues(\.count)
        return ProjectType.allCases.compactMap { type in counts[type].map { (type, $0) } }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        List(selection: $selection) {
            Section("Library") {
                Label("All Projects", systemImage: "square.grid.2x2").tag(SidebarSelection.all)
                Label("Bookmarks", systemImage: "star.fill").tag(SidebarSelection.bookmarks)
                Label("Env Vault", systemImage: "lock.shield").tag(SidebarSelection.envVault)
            }

            if !typeCounts.isEmpty {
                Section("Project Type") {
                    ForEach(typeCounts, id: \.0) { type, count in
                        Label {
                            HStack {
                                Text(type.label)
                                Spacer()
                                Text("\(count)").foregroundStyle(.secondary).font(.caption)
                            }
                        } icon: {
                            Image(systemName: type.symbolName).foregroundStyle(type.tint)
                        }
                        .tag(SidebarSelection.type(type))
                    }
                }
            }

            Section("Scan Roots") {
                ForEach(store.roots) { root in
                    HStack(spacing: 6) {
                        Image(systemName: root.isReachable ? "folder" : "externaldrive.badge.xmark")
                            .foregroundStyle(root.isReachable ? Color.secondary : Color.orange)
                        Text(root.displayName)
                            .lineLimit(1)
                        Spacer()
                        if coordinator.scanningRootIDs.contains(root.id) {
                            ProgressView().controlSize(.small)
                        }
                        Toggle("", isOn: Binding(
                            get: { root.isEnabled },
                            set: { store.setRootEnabled(root, enabled: $0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                    }
                    .contextMenu {
                        Button("Remove", role: .destructive) { coordinator.removeRoot(root) }
                    }
                }

                Button {
                    RootFolderPicker.choose { url in
                        guard let url else { return }
                        coordinator.addRoot(url: url)
                    }
                } label: {
                    Label("Add Folder…", systemImage: "plus.circle")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
            }
        }
        .listStyle(.sidebar)
        .background(.regularMaterial)
        .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    showingSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .help("Settings")
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
    }
}
