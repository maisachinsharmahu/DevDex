import Foundation

/// Orchestrates the "must not feel any lag" flow: the store already paints
/// instantly from its cached index.json on launch (ProjectIndexStore.init),
/// so this coordinator's only job is to run reconciliation scans in the
/// background and stream their results back in small batches, never
/// blocking the UI thread on a full walk.
@MainActor
final class ScanCoordinator: ObservableObject {
    @Published private(set) var scanningRootIDs: Set<UUID> = []

    private let store: ProjectIndexStore
    private var watchers: [UUID: DirectoryWatcher] = [:]
    private var debounceTasks: [UUID: Task<Void, Never>] = [:]
    private var periodicTimer: Timer?

    private static let batchSize = 25
    private static let debounceSeconds: UInt64 = 3
    private static let periodicSafetyNetInterval: TimeInterval = 45 * 60

    init(store: ProjectIndexStore) {
        self.store = store
    }

    func start() {
        for root in store.roots where root.isEnabled {
            reconcile(root: root)
            watch(root: root)
        }
        schedulePeriodicSafetyNet()
    }

    func addRoot(url: URL) {
        let root = ScanRoot(path: url.path)
        store.addRoot(root)
        reconcile(root: root)
        watch(root: root)
    }

    func removeRoot(_ root: ScanRoot) {
        watchers[root.id]?.stop()
        watchers[root.id] = nil
        debounceTasks[root.id]?.cancel()
        debounceTasks[root.id] = nil
        store.removeRoot(root)
    }

    func rescanNow() {
        for root in store.roots where root.isEnabled {
            reconcile(root: root)
        }
    }

    // MARK: - Watching

    private func watch(root: ScanRoot) {
        guard root.isReachable else { return }
        watchers[root.id] = DirectoryWatcher(path: root.path) { [weak self] in
            self?.debouncedReconcile(rootID: root.id)
        }
    }

    private func debouncedReconcile(rootID: UUID) {
        debounceTasks[rootID]?.cancel()
        debounceTasks[rootID] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.debounceSeconds * 1_000_000_000)
            guard !Task.isCancelled, let self, let root = self.store.roots.first(where: { $0.id == rootID }) else { return }
            self.reconcile(root: root)
        }
    }

    private func schedulePeriodicSafetyNet() {
        periodicTimer?.invalidate()
        periodicTimer = Timer.scheduledTimer(withTimeInterval: Self.periodicSafetyNetInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.rescanNow() }
        }
    }

    // MARK: - Reconciliation

    private func reconcile(root: ScanRoot) {
        guard root.isReachable else { return }
        guard !scanningRootIDs.contains(root.id) else { return }
        scanningRootIDs.insert(root.id)

        let isFirstScan = root.lastFullScanDate == nil
        let reconciliation: ProjectScanner.ReconciliationContext? = isFirstScan ? nil : ProjectScanner.ReconciliationContext(
            knownMTimes: store.knownMTimes[root.id] ?? [:],
            knownRecords: store.knownRecordsByRoot[root.id] ?? [:]
        )

        Task.detached(priority: .utility) { [weak self] in
            var batch: [ProjectRecord] = []
            var seenPaths = Set<String>()

            func flush() async {
                guard !batch.isEmpty else { return }
                let toApply = batch
                batch = []
                await MainActor.run { self?.store.upsert(records: toApply) }
            }

            ProjectScanner.scan(root: root, reconciliation: reconciliation) { record in
                seenPaths.insert(record.id)
                batch.append(record)
                if batch.count >= Self.batchSize {
                    let toApply = batch
                    batch = []
                    Task { @MainActor in self?.store.upsert(records: toApply) }
                }
            }
            await flush()

            await MainActor.run {
                self?.store.pruneMissingRecords(rootID: root.id, stillPresent: seenPaths)
                self?.store.markScanned(rootID: root.id, isFullScan: isFirstScan)
                self?.scanningRootIDs.remove(root.id)
            }
        }
    }
}
