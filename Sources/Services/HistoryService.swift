import AppKit

@MainActor
final class HistoryService {
    static let shared = HistoryService()
    static let defaultMaxItems = 50
    static let defaultMaxUnpinnedBytes = 200 * 1024 * 1024

    private(set) var items: [ClipboardItem] = []
    var onCapture: (() -> Void)?
    private let pasteboard: NSPasteboard
    private var lastChangeCount: Int
    private var timer: Timer?
    private let maxItems: Int
    /// Cap on memory held by unpinned entries; oldest unpinned entries are dropped first.
    private let maxUnpinnedBytes: Int

    init(pasteboard: NSPasteboard = .general,
         maxItems: Int = defaultMaxItems,
         maxUnpinnedBytes: Int = defaultMaxUnpinnedBytes,
         monitorPasteboard: Bool = true) {
        self.pasteboard = pasteboard
        self.maxItems = maxItems
        self.maxUnpinnedBytes = maxUnpinnedBytes
        self.lastChangeCount = pasteboard.changeCount
        if monitorPasteboard {
            startMonitoring()
        }
    }

    private func startMonitoring() {
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPasteboard() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func checkPasteboard() {
        let changeCount = pasteboard.changeCount
        guard changeCount != lastChangeCount else { return }
        lastChangeCount = changeCount
        guard let item = ClipboardItem.fromPasteboard(pasteboard) else { return }
        insert(item)
        onCapture?()
    }

    func insert(_ item: ClipboardItem) {
        if let index = items.firstIndex(where: { $0.contentMatches(item) }) {
            let existing = items.remove(at: index)
            // Same text, but keep the newest copy's formatting. Pinned entries keep their
            // place; unpinned ones move to the top.
            let updated = item.preservingIdentity(of: existing)
            items.insert(updated, at: existing.pinned ? index : pinnedCount)
        } else {
            items.insert(item, at: pinnedCount)
        }
        trim()
    }

    private var pinnedCount: Int {
        items.prefix { $0.pinned }.count
    }

    private func trim() {
        var kept: [ClipboardItem] = []
        var unpinned = 0
        var unpinnedBytes = 0
        for item in items {
            if item.pinned {
                kept.append(item)
            } else if unpinned < maxItems, unpinnedBytes + item.byteCount <= maxUnpinnedBytes {
                kept.append(item)
                unpinned += 1
                unpinnedBytes += item.byteCount
            }
        }
        items = kept
    }

    func paste(_ item: ClipboardItem) {
        item.writeToPasteboard(to: pasteboard)
        lastChangeCount = pasteboard.changeCount
        guard !item.pinned, let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items.insert(items.remove(at: index), at: pinnedCount)
    }

    func togglePin(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].pinned.toggle()
        let pinned = items.filter(\.pinned)
        let unpinned = items.filter { !$0.pinned }
        items = pinned + unpinned
    }

    func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    func clearUnpinned() {
        items.removeAll { !$0.pinned }
    }
}
