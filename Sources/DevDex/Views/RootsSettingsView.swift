import SwiftUI

struct RootsSettingsView: View {
    @EnvironmentObject var store: ProjectIndexStore
    @EnvironmentObject var coordinator: ScanCoordinator

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if store.roots.isEmpty {
                Text("No scan roots yet.").foregroundStyle(.secondary)
            } else {
                Table(store.roots) {
                    TableColumn("Folder") { root in
                        HStack {
                            Image(systemName: root.isReachable ? "folder" : "externaldrive.badge.xmark")
                            Text(root.path).lineLimit(1)
                        }
                    }
                    TableColumn("Last Scanned") { root in
                        Text(root.lastReconcileDate.map(dateFormatter.string) ?? "Never")
                            .foregroundStyle(.secondary)
                    }
                    TableColumn("") { root in
                        HStack {
                            Toggle("", isOn: Binding(
                                get: { root.isEnabled },
                                set: { store.setRootEnabled(root, enabled: $0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            Button(role: .destructive) {
                                coordinator.removeRoot(root)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .width(90)
                }
                .frame(minHeight: 160)
            }

            Button {
                RootFolderPicker.choose { url in
                    guard let url else { return }
                    coordinator.addRoot(url: url)
                }
            } label: {
                Label("Add Folder…", systemImage: "plus")
            }
        }
    }
}
