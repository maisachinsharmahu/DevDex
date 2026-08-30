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
    @FocusState private var isSearchFocused: Bool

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

    private struct DateGroup: Identifiable {
        let id: String
        let label: String
        let records: [ProjectRecord]
    }

    private static let monthYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "LLLL yyyy"
        return formatter
    }()

    /// Matches Finder's "Date Last Opened" arrangement: Today / Yesterday /
    /// Previous 7 Days / Previous 30 Days, then a bucket per calendar month
    /// for anything older. Only meaningful when the list is actually
    /// ordered by date -- sorting by Name or Type scatters unrelated dates
    /// next to each other, so grouping would just look broken.
    private func dateBucketLabel(for date: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let startOfDate = calendar.startOfDay(for: date)
        let startOfNow = calendar.startOfDay(for: now)
        let daysAgo = calendar.dateComponents([.day], from: startOfDate, to: startOfNow).day ?? 0
        if daysAgo <= 7 { return "Previous 7 Days" }
        if daysAgo <= 30 { return "Previous 30 Days" }
        return Self.monthYearFormatter.string(from: date)
    }

    private var groupedByDate: [DateGroup] {
        guard sortOrder == .lastActivity else {
            return [DateGroup(id: "all", label: "", records: filtered)]
        }
        let now = Date()
        let calendar = Calendar.current
        var order: [String] = []
        var buckets: [String: [ProjectRecord]] = [:]
        for record in filtered {
            let label = dateBucketLabel(for: record.lastActivityDate, now: now, calendar: calendar)
            if buckets[label] == nil {
                buckets[label] = []
                order.append(label)
            }
            buckets[label]?.append(record)
        }
        return order.map { DateGroup(id: $0, label: $0, records: buckets[$0] ?? []) }
    }

    @ViewBuilder
    private func sectionHeader(_ label: String) -> some View {
        if !label.isEmpty {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            if filtered.isEmpty {
                emptyState
            } else if isListMode {
                List {
                    ForEach(groupedByDate) { group in
                        Section {
                            ForEach(group.records) { project in
                                ProjectCardView(project: project)
                                    .frame(maxWidth: 340, alignment: .leading)
                                    .listRowSeparator(.hidden)
                            }
                        } header: {
                            sectionHeader(group.label)
                        }
                    }
                }
                .listStyle(.plain)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        ForEach(groupedByDate) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                sectionHeader(group.label)
                                LazyVGrid(columns: columns, spacing: 14) {
                                    ForEach(group.records) { project in
                                        ProjectCardView(project: project)
                                    }
                                }
                            }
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
