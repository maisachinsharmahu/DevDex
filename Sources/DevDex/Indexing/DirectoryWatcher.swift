import Foundation
import CoreServices

/// Wraps FSEvents to give a coarse "something changed somewhere under this
/// path" signal per watched scan root.
///
/// This is a deliberately different use of file-system events than the one
/// that burned ClipShot: ClipShot needed near-real-time notice of *one
/// specific file's arrival* (a screenshot), where coalescing caused missed
/// or delayed single-file events that mattered because the feature's whole
/// value was reacting within a couple of seconds. DevDex only needs a
/// coarse "re-check this subtree" nudge to decide whether to re-run the
/// already-cheap, mtime-pruned reconciliation pass (see ProjectScanner's
/// ReconciliationContext) -- a false positive costs one cheap walk, and a
/// missed/coalesced event is self-healed by ScanCoordinator's periodic
/// safety-net rescan. Directory-level granularity only (no per-file
/// events), multi-second latency -- coalescing here is a feature, not a bug.
final class DirectoryWatcher {
    private var streamRef: FSEventStreamRef?
    private let onChange: () -> Void

    init(path: String, onChange: @escaping () -> Void) {
        self.onChange = onChange
        start(path: path)
    }

    deinit {
        stop()
    }

    private func start(path: String) {
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let callback: FSEventStreamCallback = { _, clientCallBackInfo, _, _, _, _ in
            guard let info = clientCallBackInfo else { return }
            let watcher = Unmanaged<DirectoryWatcher>.fromOpaque(info).takeUnretainedValue()
            DispatchQueue.main.async { watcher.onChange() }
        }

        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            callback,
            &context,
            [path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            3.0, // seconds -- coalescing window; a nudge, not a stopwatch
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer | kFSEventStreamCreateFlagWatchRoot)
        ) else { return }

        streamRef = stream
        FSEventStreamSetDispatchQueue(stream, DispatchQueue.global(qos: .utility))
        FSEventStreamStart(stream)
    }

    func stop() {
        guard let stream = streamRef else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        streamRef = nil
    }
}
