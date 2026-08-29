import SwiftUI

enum SortOrder: String, CaseIterable {
    case lastActivity = "Last Updated"
    case name = "Name"
    case type = "Type"
}

struct ProjectBrowseView: View {
    let selection: SidebarSelection

    @EnvironmentObject var store: ProjectIndexStore
    @EnvironmentObject var coordinator: ScanCoordinator
    @EnvironmentObject var ideRegistry: IDERegistry

    @State private var searchText = ""
    @State private var sortOrder: SortOrder = .lastActivity
    @State private var isListMode = false

    private let columns = [GridItem(.adaptive(minimum: 260, maximum: 340), spacing: 14)]

    private var filtered: [ProjectRecord] {
        var records = store.allRecords

        switch selection {
        case .all: break
        case .bookmarks: records = records.filter { store.isBookmarked($0.path) }
        case .type(let type): records = records.filter { $0.primaryType == type || $0.secondaryTypes.contains(type) }
        case .envVault: break
        }

        if !searchText.isEmpty {
            let q = searchText.lowercased()
            records = records.filter {
                $0.displayName.lowercased().contains(q)
                    || $0.folderName.lowercased().contains(q)
                    || $0.primaryType.label.lowercased().contains(q)
            }
        }

        switch sortOrder {
        case .lastActivity: records.sort { $0.lastActivityDate > $1.lastActivityDate }
        case .name: records.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        case .type: records.sort { $0.primaryType.label < $1.primaryType.label }
        }

        return records
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            if filtered.isEmpty {
                emptyState
            } else if isListMode {
                List(filtered) { project in
                    ProjectCardView(project: project)
                        .listRowSeparator(.hidden)
                }
                .listStyle(.plain)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(filtered) { project in
                            ProjectCardView(project: project)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .background(.background)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search projects", text: $searchText)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .frame(maxWidth: 420)

            Spacer()

            Picker("Sort", selection: $sortOrder) {
                ForEach(SortOrder.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: 160)

            Button {
                isListMode.toggle()
            } label: {
                Image(systemName: isListMode ? "square.grid.2x2" : "list.bullet")
            }
            .help(isListMode ? "Grid view" : "List view")

            if coordinator.scanningRootIDs.isEmpty {
                Button {
                    coordinator.rescanNow()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Rescan now")
            } else {
                ProgressView().controlSize(.small)
            }

            if !ideRegistry.installed.isEmpty {
                Divider().frame(height: 20)
                HStack(spacing: 4) {
                    ForEach(ideRegistry.installed) { ide in
                        Image(nsImage: ide.icon)
                            .resizable()
                            .frame(width: 18, height: 18)
                            .opacity(0.85)
                            .help(ide.displayName)
                    }
                }
            }
        }
        .padding(12)
        .background(.regularMaterial)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "questionmark.folder")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text(searchText.isEmpty ? "No projects here yet" : "No matches")
                .font(.title3)
            Text(searchText.isEmpty
                 ? "DevDex is scanning your added folders. Projects will appear here as they're found."
                 : "Try a different search.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
